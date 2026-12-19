ALTER TABLE sidewave_messages ADD COLUMN IF NOT EXISTS attachment jsonb;
ALTER TABLE sidewave_profiles ADD COLUMN IF NOT EXISTS muted_categories text[] NOT NULL DEFAULT '{}';
-- A push registration belongs to a sign-in session. Removing that session
-- also removes queued deliveries for this installation.
CREATE TABLE IF NOT EXISTS sidewave_push (
 session_id text PRIMARY KEY REFERENCES sessions(id) ON DELETE CASCADE,
 token text UNIQUE NOT NULL,
 bound_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS sidewave_push_outbox (
 alert integer REFERENCES sidewave_alerts(id) ON DELETE CASCADE,
 session_id text REFERENCES sidewave_push(session_id) ON DELETE CASCADE,
 attempts integer NOT NULL DEFAULT 0,
 due_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(alert,session_id)
);
CREATE INDEX IF NOT EXISTS sidewave_push_due ON sidewave_push_outbox(due_at);
ALTER TABLE sidewave_alerts ADD COLUMN IF NOT EXISTS category text;
UPDATE sidewave_alerts SET category=CASE WHEN kind='message' THEN 'messages' WHEN kind IN ('like','reply') THEN 'discussion' ELSE 'social' END WHERE category IS NULL;
