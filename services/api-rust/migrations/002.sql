ALTER TABLE berilyon_people ADD COLUMN IF NOT EXISTS bio text NOT NULL DEFAULT '';
      ALTER TABLE berilyon_people ADD COLUMN IF NOT EXISTS avatar text;
      ALTER TABLE berilyon_people ADD COLUMN IF NOT EXISTS banner text;
      ALTER TABLE berilyon_people ADD COLUMN IF NOT EXISTS color text NOT NULL DEFAULT '#8b7cf8';
      ALTER TABLE berilyon_conversations ADD COLUMN IF NOT EXISTS description text NOT NULL DEFAULT '';
      ALTER TABLE berilyon_conversations ADD COLUMN IF NOT EXISTS icon text;
      ALTER TABLE berilyon_conversations ADD COLUMN IF NOT EXISTS banner text;
      ALTER TABLE berilyon_messages ADD COLUMN IF NOT EXISTS edited_at timestamptz;
      ALTER TABLE berilyon_messages ADD COLUMN IF NOT EXISTS attachments jsonb NOT NULL DEFAULT '[]';
      ALTER TABLE berilyon_messages DROP CONSTRAINT IF EXISTS berilyon_messages_text_check;
      ALTER TABLE berilyon_messages ADD CONSTRAINT berilyon_messages_text_check CHECK(length(text) BETWEEN 0 AND 4000);
      CREATE TABLE IF NOT EXISTS berilyon_relationships (
        id uuid PRIMARY KEY, pair_key text UNIQUE NOT NULL,
        sender_id uuid NOT NULL REFERENCES berilyon_people(id), recipient_id uuid NOT NULL REFERENCES berilyon_people(id),
        state text NOT NULL CHECK(state IN ('pending','accepted')), created_at timestamptz NOT NULL DEFAULT now(),
        CHECK(sender_id<>recipient_id)
      );
      CREATE TABLE IF NOT EXISTS berilyon_invites (
        token_hash text PRIMARY KEY, conversation_id uuid NOT NULL REFERENCES berilyon_conversations(id) ON DELETE CASCADE,
        expires_at timestamptz NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE IF NOT EXISTS berilyon_files (
        id uuid PRIMARY KEY, conversation_id uuid NOT NULL REFERENCES berilyon_conversations(id) ON DELETE CASCADE,
        owner_id uuid NOT NULL REFERENCES berilyon_people(id), name text NOT NULL, mime text NOT NULL,
        bytes bytea NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX IF NOT EXISTS berilyon_file_conversation ON berilyon_files(conversation_id);
      INSERT INTO berilyon_migrations(version) VALUES(2) ON CONFLICT DO NOTHING;
