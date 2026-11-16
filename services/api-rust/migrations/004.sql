-- Bound relationship/presence lookups as the registered user graph grows.
CREATE INDEX IF NOT EXISTS berilyon_relationship_sender ON berilyon_relationships(sender_id, created_at DESC);
CREATE INDEX IF NOT EXISTS berilyon_relationship_recipient ON berilyon_relationships(recipient_id, created_at DESC);
CREATE INDEX IF NOT EXISTS berilyon_media_job_due ON berilyon_media_jobs(next_attempt);
CREATE INDEX IF NOT EXISTS berilyon_accepted_participant_seen ON berilyon_call_participants(last_seen) WHERE state='accepted';
CREATE INDEX IF NOT EXISTS berilyon_live_call_expiry ON berilyon_calls(state, expires_at) WHERE state<>'ended';
INSERT INTO berilyon_migrations(version) VALUES(4);
