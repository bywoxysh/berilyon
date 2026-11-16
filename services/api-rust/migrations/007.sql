-- Migration 5 in builds 51–55 held only this relationship constraint.
ALTER TABLE berilyon_relationships DROP CONSTRAINT IF EXISTS berilyon_relationships_state_check;
ALTER TABLE berilyon_relationships ADD CONSTRAINT berilyon_relationships_state_check CHECK(state IN ('pending','accepted','blocked'));
INSERT INTO berilyon_migrations(version) VALUES(7) ON CONFLICT DO NOTHING;
-- Blocks belong to the actor, so either person can independently block/unblock.
CREATE TABLE IF NOT EXISTS berilyon_blocks (
    blocker_id uuid NOT NULL REFERENCES berilyon_people(id) ON DELETE CASCADE,
    blocked_id uuid NOT NULL REFERENCES berilyon_people(id) ON DELETE CASCADE,
    PRIMARY KEY(blocker_id, blocked_id),
    CHECK(blocker_id <> blocked_id)
);
INSERT INTO berilyon_blocks(blocker_id,blocked_id)
SELECT sender_id,recipient_id FROM berilyon_relationships WHERE state='blocked'
ON CONFLICT DO NOTHING;
