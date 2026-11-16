ALTER TABLE berilyon_people ADD COLUMN username text;
      ALTER TABLE berilyon_people ADD COLUMN discriminator text;
      CREATE UNIQUE INDEX berilyon_people_public_tag ON berilyon_people(lower(username),discriminator);
      CREATE FUNCTION berilyon_assign_public_tag() RETURNS trigger
      LANGUAGE plpgsql SET search_path FROM CURRENT AS $$
      BEGIN
        IF TG_OP='UPDATE' AND NEW.id IS DISTINCT FROM OLD.id THEN
          RAISE EXCEPTION 'The permanent person ID cannot change' USING ERRCODE='23514', CONSTRAINT='berilyon_person_id_immutable';
        END IF;
        NEW.username := COALESCE(NEW.username, CASE WHEN NEW.name ~ '^[A-Za-z][A-Za-z0-9_]{2,31}$' THEN NEW.name ELSE NEW.handle END);
        PERFORM pg_advisory_xact_lock(hashtextextended('berilyon:public-tag:' || lower(NEW.username),0));
        IF NEW.discriminator IS NULL THEN
          SELECT lpad((candidate % 10000)::text,4,'0') INTO NEW.discriminator
          FROM generate_series(1,10000) candidate
          WHERE NOT EXISTS(SELECT 1 FROM berilyon_people p WHERE lower(p.username)=lower(NEW.username) AND p.discriminator=lpad((candidate % 10000)::text,4,'0') AND p.id<>NEW.id)
          ORDER BY candidate LIMIT 1;
          IF NEW.discriminator IS NULL THEN
            RAISE EXCEPTION 'No discriminator is available for this username' USING ERRCODE='23514', CONSTRAINT='berilyon_public_tag_exhausted';
          END IF;
        END IF;
        RETURN NEW;
      END;
      $$;
      CREATE TRIGGER berilyon_people_assign_tag BEFORE INSERT OR UPDATE OF id,username,discriminator ON berilyon_people
        FOR EACH ROW EXECUTE FUNCTION berilyon_assign_public_tag();
      DO $$ DECLARE entry record;
      BEGIN
        FOR entry IN SELECT id FROM berilyon_people ORDER BY created_at,id LOOP
          UPDATE berilyon_people SET username=NULL,discriminator=NULL WHERE id=entry.id;
        END LOOP;
      END $$;
      ALTER TABLE berilyon_people ALTER COLUMN username SET NOT NULL;
      ALTER TABLE berilyon_people ALTER COLUMN discriminator SET NOT NULL;
      ALTER TABLE berilyon_people ADD CONSTRAINT berilyon_public_username_format CHECK(username ~ '^[A-Za-z][A-Za-z0-9_]{2,31}$');
      ALTER TABLE berilyon_people ADD CONSTRAINT berilyon_discriminator_format CHECK(discriminator ~ '^[0-9]{4}$');
      INSERT INTO berilyon_migrations(version) VALUES(3);
