-- A random reference lets the restore job honor deletions without keeping names or addresses.
ALTER TABLE users ADD COLUMN IF NOT EXISTS erasure_ref uuid NOT NULL DEFAULT gen_random_uuid();
CREATE UNIQUE INDEX IF NOT EXISTS sidewave_erasure_ref ON users(erasure_ref);
CREATE TABLE IF NOT EXISTS sidewave_erasures (
 ref uuid PRIMARY KEY,
 deleted_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS sidewave_recovery (
 owner integer PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 digest text NOT NULL,
 expires timestamptz NOT NULL DEFAULT (now()+interval '15 minutes'),
 failures integer NOT NULL DEFAULT 0 CHECK(failures BETWEEN 0 AND 5)
);
CREATE TABLE IF NOT EXISTS sidewave_recovery_requests (
 address_digest text NOT NULL, requested_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS sidewave_recovery_rate ON sidewave_recovery_requests(address_digest,requested_at);
CREATE TABLE IF NOT EXISTS sidewave_privacy_attempts (
 owner integer REFERENCES users(id) ON DELETE CASCADE, attempted_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS sidewave_privacy_rate ON sidewave_privacy_attempts(owner,attempted_at);

-- Use the same preservation rules on normal deletion and when applying erasures to a restore.
CREATE OR REPLACE FUNCTION sidewave_before_erasure() RETURNS trigger AS $$
BEGIN
 UPDATE sidewave_comments SET parent=NULL
  WHERE author<>OLD.id AND parent IN (SELECT id FROM sidewave_comments WHERE author=OLD.id);
 UPDATE sidewave_rooms r SET host=p.listener,revision=r.revision+1
  FROM (SELECT DISTINCT ON(room) room,listener FROM sidewave_participants WHERE listener<>OLD.id
   ORDER BY room,seen DESC,joined,listener) p
  WHERE r.host=OLD.id AND p.room=r.id;
 RETURN OLD;
END;
$$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS sidewave_preserve_content ON users;
CREATE TRIGGER sidewave_preserve_content BEFORE DELETE ON users FOR EACH ROW EXECUTE FUNCTION sidewave_before_erasure();

-- Pair each snapshot with a deletion list from the same database.
CREATE TABLE IF NOT EXISTS sidewave_backup_origin (
 singleton boolean PRIMARY KEY DEFAULT true CHECK(singleton),
 source_id uuid NOT NULL DEFAULT gen_random_uuid()
);
INSERT INTO sidewave_backup_origin DEFAULT VALUES ON CONFLICT DO NOTHING;

