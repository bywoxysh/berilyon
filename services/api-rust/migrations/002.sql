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
