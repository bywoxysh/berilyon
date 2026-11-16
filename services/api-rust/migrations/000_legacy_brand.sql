-- One-time compatibility boundary for databases created before the Berilyon name.
-- Renames existing objects in place; no accounts, IDs, hashes or messages copied.
DO $$
DECLARE entry record; target text;
BEGIN
  FOR entry IN SELECT c.relname FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname=current_schema() AND c.relkind IN ('r','p') AND left(c.relname,3)='qc_'
  LOOP
    target := 'berilyon_' || substr(entry.relname,4);
    IF to_regclass(format('%I.%I',current_schema(),target)) IS NOT NULL THEN
      RAISE EXCEPTION 'Both legacy and Berilyon tables exist; refusing ambiguous migration';
    END IF;
    EXECUTE format('ALTER TABLE %I.%I RENAME TO %I',current_schema(),entry.relname,target);
  END LOOP;
  FOR entry IN SELECT c.conname,t.relname FROM pg_constraint c
    JOIN pg_class t ON t.oid=c.conrelid JOIN pg_namespace n ON n.oid=t.relnamespace
    WHERE n.nspname=current_schema() AND left(c.conname,3)='qc_'
  LOOP
    EXECUTE format('ALTER TABLE %I.%I RENAME CONSTRAINT %I TO %I',current_schema(),entry.relname,entry.conname,'berilyon_'||substr(entry.conname,4));
  END LOOP;
  FOR entry IN SELECT c.relname,c.relkind FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname=current_schema() AND c.relkind IN ('i','S') AND left(c.relname,3)='qc_'
  LOOP
    EXECUTE format('ALTER %s %I.%I RENAME TO %I',CASE WHEN entry.relkind='S' THEN 'SEQUENCE' ELSE 'INDEX' END,current_schema(),entry.relname,'berilyon_'||substr(entry.relname,4));
  END LOOP;
  FOR entry IN SELECT t.tgname,c.relname FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid
    JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname=current_schema() AND NOT t.tgisinternal AND left(t.tgname,3)='qc_'
  LOOP
    EXECUTE format('ALTER TRIGGER %I ON %I.%I RENAME TO %I',entry.tgname,current_schema(),entry.relname,'berilyon_'||substr(entry.tgname,4));
  END LOOP;
  FOR entry IN SELECT p.oid,p.proname,pg_get_function_identity_arguments(p.oid) AS args
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname=current_schema() AND left(p.proname,3)='qc_'
  LOOP
    EXECUTE format('ALTER FUNCTION %I.%I(%s) RENAME TO %I',current_schema(),entry.proname,entry.args,'berilyon_'||substr(entry.proname,4));
    EXECUTE replace(replace(pg_get_functiondef(entry.oid),'qc_','berilyon_'),'qc:','berilyon:');
  END LOOP;
END $$;
