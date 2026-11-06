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
