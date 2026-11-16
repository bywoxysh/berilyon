-- Retry receipts outlive message bodies; retain only a request digest on delete.
CREATE TABLE IF NOT EXISTS berilyon_message_sends (
    conversation_id uuid NOT NULL REFERENCES berilyon_conversations(id) ON DELETE CASCADE,
    author_id uuid NOT NULL REFERENCES berilyon_people(id) ON DELETE CASCADE,
    client_id uuid NOT NULL,
    message_id uuid NOT NULL UNIQUE,
    request_hash text NOT NULL,
    deleted boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY(conversation_id, author_id, client_id)
);
INSERT INTO berilyon_message_sends(conversation_id,author_id,client_id,message_id,request_hash)
SELECT conversation_id,author_id,client_id,id,
       encode(sha256(convert_to(jsonb_build_array(text,
         ARRAY(SELECT (a->>'id')::uuid FROM jsonb_array_elements(attachments) a ORDER BY (a->>'id')::uuid))::text,'UTF8')),'hex')
FROM berilyon_messages ON CONFLICT DO NOTHING;
ALTER TABLE berilyon_messages ADD COLUMN IF NOT EXISTS revision bigint NOT NULL DEFAULT 1;
ALTER TABLE berilyon_events ADD COLUMN IF NOT EXISTS sequence bigint GENERATED ALWAYS AS IDENTITY;
CREATE UNIQUE INDEX IF NOT EXISTS berilyon_event_sequence ON berilyon_events(sequence);
CREATE INDEX IF NOT EXISTS berilyon_pending_person_delivery ON berilyon_deliveries(person_id,event_id) WHERE delivered_at IS NULL;
ALTER TABLE berilyon_people ADD COLUMN IF NOT EXISTS profile_revision bigint NOT NULL DEFAULT 1;
ALTER TABLE berilyon_conversations ADD COLUMN IF NOT EXISTS profile_revision bigint NOT NULL DEFAULT 1;
-- New clients use a distinct LiveKit identity for every accepted participation.
-- Old clients keep their existing person UUID identity.
ALTER TABLE berilyon_call_participants ADD COLUMN IF NOT EXISTS media_identity text;
UPDATE berilyon_call_participants SET media_identity=person_id::text WHERE media_identity IS NULL;
ALTER TABLE berilyon_call_participants ALTER COLUMN media_identity SET NOT NULL;
ALTER TABLE berilyon_media_jobs ADD COLUMN IF NOT EXISTS media_identity text;
UPDATE berilyon_media_jobs SET media_identity=person_id::text WHERE person_id IS NOT NULL AND media_identity IS NULL;
-- Preserve startup/binary rollback compatibility for older writers that do
-- not know the new media identity column yet.
CREATE FUNCTION berilyon_default_media_identity() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.media_identity IS NULL THEN NEW.media_identity := NEW.person_id::text; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER berilyon_participant_identity BEFORE INSERT ON berilyon_call_participants
FOR EACH ROW EXECUTE FUNCTION berilyon_default_media_identity();

-- Receipts are database invariants, including direct/legacy message writers.
CREATE FUNCTION berilyon_message_receipt() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    UPDATE berilyon_message_sends SET deleted=true WHERE message_id=OLD.id;
    RETURN OLD;
  END IF;
  IF TG_WHEN = 'AFTER' THEN
    INSERT INTO berilyon_message_sends(conversation_id,author_id,client_id,message_id,request_hash)
    VALUES(NEW.conversation_id,NEW.author_id,NEW.client_id,NEW.id,
      encode(sha256(convert_to(jsonb_build_array(NEW.text,
        ARRAY(SELECT (a->>'id')::uuid FROM jsonb_array_elements(NEW.attachments) a ORDER BY (a->>'id')::uuid))::text,'UTF8')),'hex'))
    ON CONFLICT DO NOTHING;
    RETURN NEW;
  END IF;
  IF EXISTS (SELECT 1 FROM berilyon_message_sends WHERE conversation_id=NEW.conversation_id
      AND author_id=NEW.author_id AND client_id=NEW.client_id AND deleted) THEN
    RAISE EXCEPTION 'Deleted client id cannot be reused' USING ERRCODE='23505';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER berilyon_created_send_receipt AFTER INSERT ON berilyon_messages
FOR EACH ROW EXECUTE FUNCTION berilyon_message_receipt();
CREATE TRIGGER berilyon_deleted_send_guard BEFORE INSERT ON berilyon_messages
FOR EACH ROW EXECUTE FUNCTION berilyon_message_receipt();
CREATE TRIGGER berilyon_deleted_send_receipt AFTER DELETE ON berilyon_messages
FOR EACH ROW EXECUTE FUNCTION berilyon_message_receipt();
INSERT INTO berilyon_migrations(version) VALUES(5) ON CONFLICT DO NOTHING;
