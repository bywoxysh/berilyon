-- Bound relationship/presence lookups as the registered user graph grows.
CREATE INDEX IF NOT EXISTS qc_relationship_sender ON qc_relationships(sender_id, created_at DESC);
CREATE INDEX IF NOT EXISTS qc_relationship_recipient ON qc_relationships(recipient_id, created_at DESC);
CREATE INDEX IF NOT EXISTS qc_media_job_due ON qc_media_jobs(next_attempt);
CREATE INDEX IF NOT EXISTS qc_accepted_participant_seen ON qc_call_participants(last_seen) WHERE state='accepted';
CREATE INDEX IF NOT EXISTS qc_live_call_expiry ON qc_calls(state, expires_at) WHERE state<>'ended';
INSERT INTO qc_migrations(version) VALUES(4);
