-- Development database only. Floot already provides these tables.
CREATE TABLE IF NOT EXISTS users (
  id serial PRIMARY KEY, email text NOT NULL, display_name text NOT NULL,
  avatar_url text, role text NOT NULL DEFAULT 'user' CHECK(role IN ('user','admin')),
  created_at timestamptz DEFAULT now(), updated_at timestamptz DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS users_email_normalized ON users(lower(email));
CREATE TABLE IF NOT EXISTS user_passwords (
  id serial PRIMARY KEY, user_id integer NOT NULL UNIQUE REFERENCES users ON DELETE CASCADE,
  password_hash text NOT NULL, created_at timestamptz DEFAULT now()
);
CREATE TABLE IF NOT EXISTS sessions (
  id text PRIMARY KEY, user_id integer NOT NULL REFERENCES users ON DELETE CASCADE,
  created_at timestamptz DEFAULT now(), last_accessed timestamptz DEFAULT now(), expires_at timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS login_attempts (
  id serial PRIMARY KEY, email text NOT NULL, attempted_at timestamptz DEFAULT now(), success boolean
);
CREATE INDEX IF NOT EXISTS login_time ON login_attempts(email, attempted_at);
CREATE TABLE IF NOT EXISTS sidewave_listener_state (
  user_id integer PRIMARY KEY REFERENCES users ON DELETE CASCADE,
  revision integer NOT NULL DEFAULT 1 CHECK (revision > 0),
  data jsonb NOT NULL CHECK (jsonb_typeof(data) = 'object'),
  updated_at timestamptz NOT NULL DEFAULT now()
);
