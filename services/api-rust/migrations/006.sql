-- Reply references survive target deletion without retaining quoted contents.
ALTER TABLE berilyon_messages ADD COLUMN reply_to_id uuid;
ALTER TABLE berilyon_messages ADD COLUMN mentions jsonb NOT NULL DEFAULT '[]';
CREATE INDEX berilyon_message_replies ON berilyon_messages(reply_to_id) WHERE reply_to_id IS NOT NULL;

-- Keep the original two-element digest for requests without a reply. Existing
-- receipts (including deleted messages) must remain retryable after migration.
CREATE FUNCTION berilyon_send_digest(body text, files uuid[], reply uuid)
RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT encode(sha256(convert_to(
    (CASE WHEN reply IS NULL THEN jsonb_build_array(body,files)
          ELSE jsonb_build_array(body,files,reply) END)::text,'UTF8')),'hex')
$$;
CREATE OR REPLACE FUNCTION berilyon_message_receipt() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    UPDATE berilyon_message_sends SET deleted=true WHERE message_id=OLD.id;
    RETURN OLD;
  END IF;
  IF TG_WHEN = 'AFTER' THEN
    INSERT INTO berilyon_message_sends(conversation_id,author_id,client_id,message_id,request_hash)
    VALUES(NEW.conversation_id,NEW.author_id,NEW.client_id,NEW.id,
      berilyon_send_digest(NEW.text,
        ARRAY(SELECT (a->>'id')::uuid FROM jsonb_array_elements(NEW.attachments) a ORDER BY (a->>'id')::uuid),
        NEW.reply_to_id)) ON CONFLICT DO NOTHING;
    RETURN NEW;
  END IF;
  IF NEW.reply_to_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM berilyon_messages WHERE id=NEW.reply_to_id AND conversation_id=NEW.conversation_id
  ) THEN
    RAISE EXCEPTION 'Reply target is unavailable' USING ERRCODE='23514';
  END IF;
  IF EXISTS (SELECT 1 FROM berilyon_message_sends WHERE conversation_id=NEW.conversation_id
      AND author_id=NEW.author_id AND client_id=NEW.client_id AND deleted) THEN
    RAISE EXCEPTION 'Deleted client id cannot be reused' USING ERRCODE='23505';
  END IF;
  RETURN NEW;
END $$;
INSERT INTO berilyon_migrations(version) VALUES(6);
