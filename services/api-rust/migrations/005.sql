ALTER TABLE berilyon_relationships DROP CONSTRAINT IF EXISTS berilyon_relationships_state_check;
ALTER TABLE berilyon_relationships ADD CONSTRAINT berilyon_relationships_state_check CHECK(state IN ('pending','accepted','blocked'));
INSERT INTO berilyon_migrations(version) VALUES(5) ON CONFLICT DO NOTHING;
