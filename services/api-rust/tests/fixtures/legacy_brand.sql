CREATE TABLE IF NOT EXISTS qc_migrations (version integer PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now());
      CREATE TABLE IF NOT EXISTS qc_people (
        id uuid PRIMARY KEY, handle text UNIQUE NOT NULL, name text NOT NULL,
        password_hash text, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE IF NOT EXISTS qc_sessions (
        id uuid PRIMARY KEY, person_id uuid NOT NULL REFERENCES qc_people(id) ON DELETE CASCADE,
        token_hash text UNIQUE NOT NULL, expires_at timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX IF NOT EXISTS qc_session_person ON qc_sessions(person_id);
      CREATE TABLE IF NOT EXISTS qc_conversations (
        id uuid PRIMARY KEY, kind text NOT NULL CHECK(kind IN ('direct','group')),
        name text, direct_key text UNIQUE, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE IF NOT EXISTS qc_members (
        conversation_id uuid REFERENCES qc_conversations(id) ON DELETE CASCADE,
        person_id uuid REFERENCES qc_people(id) ON DELETE CASCADE,
        role text NOT NULL CHECK(role IN ('owner','member')),
        PRIMARY KEY(conversation_id,person_id)
      );
      CREATE INDEX IF NOT EXISTS qc_member_person ON qc_members(person_id,conversation_id);
      CREATE TABLE IF NOT EXISTS qc_messages (
        id uuid PRIMARY KEY, position bigint GENERATED ALWAYS AS IDENTITY UNIQUE,
        conversation_id uuid NOT NULL REFERENCES qc_conversations(id) ON DELETE CASCADE,
        author_id uuid NOT NULL REFERENCES qc_people(id), client_id uuid NOT NULL,
        text text NOT NULL CHECK(length(text) BETWEEN 1 AND 4000),
        created_at timestamptz NOT NULL DEFAULT now(),
        UNIQUE(conversation_id,author_id,client_id)
      );
      CREATE INDEX IF NOT EXISTS qc_messages_history ON qc_messages(conversation_id,position DESC);
      CREATE TABLE IF NOT EXISTS qc_calls (
        id uuid PRIMARY KEY, conversation_id uuid NOT NULL REFERENCES qc_conversations(id) ON DELETE CASCADE,
        initiator_id uuid NOT NULL REFERENCES qc_people(id),
        state text NOT NULL CHECK(state IN ('ringing','active','ended')),
        reason text, expires_at timestamptz, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE UNIQUE INDEX IF NOT EXISTS qc_one_call ON qc_calls(conversation_id) WHERE state <> 'ended';
      CREATE TABLE IF NOT EXISTS qc_call_participants (
        call_id uuid REFERENCES qc_calls(id) ON DELETE CASCADE,
        person_id uuid REFERENCES qc_people(id),
        state text NOT NULL CHECK(state IN ('accepted','declined','left')),
        last_seen timestamptz NOT NULL DEFAULT now(),
        PRIMARY KEY(call_id,person_id)
      );
      CREATE TABLE IF NOT EXISTS qc_events (
        id uuid PRIMARY KEY, payload jsonb NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE IF NOT EXISTS qc_deliveries (
        event_id uuid REFERENCES qc_events(id) ON DELETE CASCADE,
        person_id uuid REFERENCES qc_people(id) ON DELETE CASCADE,
        delivered_at timestamptz, PRIMARY KEY(event_id,person_id)
      );
      CREATE INDEX IF NOT EXISTS qc_pending_delivery ON qc_deliveries(event_id) WHERE delivered_at IS NULL;
      CREATE TABLE IF NOT EXISTS qc_media_jobs (
        job_key text PRIMARY KEY, call_id uuid NOT NULL REFERENCES qc_calls(id) ON DELETE CASCADE,
        person_id uuid, attempts integer NOT NULL DEFAULT 0,
        next_attempt timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX IF NOT EXISTS qc_expiring_session ON qc_sessions(expires_at);
      INSERT INTO qc_migrations(version) VALUES(1) ON CONFLICT DO NOTHING;

ALTER TABLE qc_people ADD COLUMN IF NOT EXISTS bio text NOT NULL DEFAULT '';
      ALTER TABLE qc_people ADD COLUMN IF NOT EXISTS avatar text;
      ALTER TABLE qc_people ADD COLUMN IF NOT EXISTS banner text;
      ALTER TABLE qc_people ADD COLUMN IF NOT EXISTS color text NOT NULL DEFAULT '#8b7cf8';
      ALTER TABLE qc_conversations ADD COLUMN IF NOT EXISTS description text NOT NULL DEFAULT '';
      ALTER TABLE qc_conversations ADD COLUMN IF NOT EXISTS icon text;
      ALTER TABLE qc_conversations ADD COLUMN IF NOT EXISTS banner text;
      ALTER TABLE qc_messages ADD COLUMN IF NOT EXISTS edited_at timestamptz;
      ALTER TABLE qc_messages ADD COLUMN IF NOT EXISTS attachments jsonb NOT NULL DEFAULT '[]';
      ALTER TABLE qc_messages DROP CONSTRAINT IF EXISTS qc_messages_text_check;
      ALTER TABLE qc_messages ADD CONSTRAINT qc_messages_text_check CHECK(length(text) BETWEEN 0 AND 4000);
      CREATE TABLE IF NOT EXISTS qc_relationships (
        id uuid PRIMARY KEY, pair_key text UNIQUE NOT NULL,
        sender_id uuid NOT NULL REFERENCES qc_people(id), recipient_id uuid NOT NULL REFERENCES qc_people(id),
        state text NOT NULL CHECK(state IN ('pending','accepted')), created_at timestamptz NOT NULL DEFAULT now(),
        CHECK(sender_id<>recipient_id)
      );
      CREATE TABLE IF NOT EXISTS qc_invites (
        token_hash text PRIMARY KEY, conversation_id uuid NOT NULL REFERENCES qc_conversations(id) ON DELETE CASCADE,
        expires_at timestamptz NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE IF NOT EXISTS qc_files (
        id uuid PRIMARY KEY, conversation_id uuid NOT NULL REFERENCES qc_conversations(id) ON DELETE CASCADE,
        owner_id uuid NOT NULL REFERENCES qc_people(id), name text NOT NULL, mime text NOT NULL,
        bytes bytea NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX IF NOT EXISTS qc_file_conversation ON qc_files(conversation_id);
      INSERT INTO qc_migrations(version) VALUES(2) ON CONFLICT DO NOTHING;

ALTER TABLE qc_people ADD COLUMN username text;
      ALTER TABLE qc_people ADD COLUMN discriminator text;
      CREATE UNIQUE INDEX qc_people_public_tag ON qc_people(lower(username),discriminator);
      CREATE FUNCTION qc_assign_public_tag() RETURNS trigger
      LANGUAGE plpgsql SET search_path FROM CURRENT AS $$
      BEGIN
        IF TG_OP='UPDATE' AND NEW.id IS DISTINCT FROM OLD.id THEN
          RAISE EXCEPTION 'The permanent person ID cannot change' USING ERRCODE='23514', CONSTRAINT='qc_person_id_immutable';
        END IF;
        NEW.username := COALESCE(NEW.username, CASE WHEN NEW.name ~ '^[A-Za-z][A-Za-z0-9_]{2,31}$' THEN NEW.name ELSE NEW.handle END);
        PERFORM pg_advisory_xact_lock(hashtextextended('qc:public-tag:' || lower(NEW.username),0));
        IF NEW.discriminator IS NULL THEN
          SELECT lpad((candidate % 10000)::text,4,'0') INTO NEW.discriminator
          FROM generate_series(1,10000) candidate
          WHERE NOT EXISTS(SELECT 1 FROM qc_people p WHERE lower(p.username)=lower(NEW.username) AND p.discriminator=lpad((candidate % 10000)::text,4,'0') AND p.id<>NEW.id)
          ORDER BY candidate LIMIT 1;
          IF NEW.discriminator IS NULL THEN
            RAISE EXCEPTION 'No discriminator is available for this username' USING ERRCODE='23514', CONSTRAINT='qc_public_tag_exhausted';
          END IF;
        END IF;
        RETURN NEW;
      END;
      $$;
      CREATE TRIGGER qc_people_assign_tag BEFORE INSERT OR UPDATE OF id,username,discriminator ON qc_people
        FOR EACH ROW EXECUTE FUNCTION qc_assign_public_tag();
      DO $$ DECLARE entry record;
      BEGIN
        FOR entry IN SELECT id FROM qc_people ORDER BY created_at,id LOOP
          UPDATE qc_people SET username=NULL,discriminator=NULL WHERE id=entry.id;
        END LOOP;
      END $$;
      ALTER TABLE qc_people ALTER COLUMN username SET NOT NULL;
      ALTER TABLE qc_people ALTER COLUMN discriminator SET NOT NULL;
      ALTER TABLE qc_people ADD CONSTRAINT qc_public_username_format CHECK(username ~ '^[A-Za-z][A-Za-z0-9_]{2,31}$');
      ALTER TABLE qc_people ADD CONSTRAINT qc_discriminator_format CHECK(discriminator ~ '^[0-9]{4}$');
      INSERT INTO qc_migrations(version) VALUES(3);

-- Bound relationship/presence lookups as the registered user graph grows.
CREATE INDEX IF NOT EXISTS qc_relationship_sender ON qc_relationships(sender_id, created_at DESC);
CREATE INDEX IF NOT EXISTS qc_relationship_recipient ON qc_relationships(recipient_id, created_at DESC);
CREATE INDEX IF NOT EXISTS qc_media_job_due ON qc_media_jobs(next_attempt);
CREATE INDEX IF NOT EXISTS qc_accepted_participant_seen ON qc_call_participants(last_seen) WHERE state='accepted';
CREATE INDEX IF NOT EXISTS qc_live_call_expiry ON qc_calls(state, expires_at) WHERE state<>'ended';
INSERT INTO qc_migrations(version) VALUES(4);

INSERT INTO qc_people(id,handle,name,password_hash) VALUES
 ('11111111-1111-4111-8111-111111111111','legacy_a','legacy_a','unchanged-hash'),
 ('22222222-2222-4222-8222-222222222222','legacy_b','legacy_b','another-hash');
INSERT INTO qc_conversations(id,kind,name) VALUES ('33333333-3333-4333-8333-333333333333','group','Existing group');
INSERT INTO qc_members(conversation_id,person_id,role) VALUES
 ('33333333-3333-4333-8333-333333333333','11111111-1111-4111-8111-111111111111','owner'),
 ('33333333-3333-4333-8333-333333333333','22222222-2222-4222-8222-222222222222','member');
INSERT INTO qc_messages(id,conversation_id,author_id,client_id,text) VALUES
 ('44444444-4444-4444-8444-444444444444','33333333-3333-4333-8333-333333333333','11111111-1111-4111-8111-111111111111','55555555-5555-4555-8555-555555555555','Preserved message');
INSERT INTO qc_files(id,conversation_id,owner_id,name,mime,bytes) VALUES
 ('66666666-6666-4666-8666-666666666666','33333333-3333-4333-8333-333333333333','11111111-1111-4111-8111-111111111111','old.txt','text/plain','unchanged-bytes');
