-- Opt in explicitly. No existing account is added to community search.
CREATE TABLE IF NOT EXISTS sidewave_profiles (
  user_id integer PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  handle text NOT NULL UNIQUE CHECK(handle ~ '^[a-z0-9_]{3,24}$'),
  name text NOT NULL CHECK(char_length(btrim(name)) BETWEEN 1 AND 32),
  bio text NOT NULL DEFAULT '' CHECK(char_length(bio)<=160),
  private boolean NOT NULL DEFAULT true,
  listed boolean NOT NULL DEFAULT false,
  messages text NOT NULL DEFAULT 'mutual' CHECK(messages IN ('everyone','mutual','none')),
  alerts boolean NOT NULL DEFAULT true,
  revision integer NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS sidewave_follows (
  follower integer REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  target integer REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  accepted boolean NOT NULL,
  PRIMARY KEY(follower,target), CHECK(follower<>target)
);
CREATE INDEX IF NOT EXISTS sidewave_follows_received ON sidewave_follows(target,accepted);
CREATE TABLE IF NOT EXISTS sidewave_blocks (
  actor integer REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  target integer REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  PRIMARY KEY(actor,target), CHECK(actor<>target)
);
CREATE INDEX IF NOT EXISTS sidewave_blocks_received ON sidewave_blocks(target);
CREATE TABLE IF NOT EXISTS sidewave_messages (
  id serial PRIMARY KEY, sender integer NOT NULL REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  recipient integer NOT NULL REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  body text NOT NULL CHECK(char_length(btrim(body)) BETWEEN 1 AND 1500),
  nonce uuid NOT NULL, sent_at timestamptz NOT NULL DEFAULT now(), seen boolean NOT NULL DEFAULT false,
  UNIQUE(sender,nonce), CHECK(sender<>recipient)
);
CREATE INDEX IF NOT EXISTS sidewave_messages_by_pair ON sidewave_messages(sender,recipient,id DESC);
CREATE INDEX IF NOT EXISTS sidewave_messages_unread ON sidewave_messages(recipient,id DESC) WHERE NOT seen;
CREATE TABLE IF NOT EXISTS sidewave_comments (
  id serial PRIMARY KEY, author integer NOT NULL REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  episode text NOT NULL, parent integer REFERENCES sidewave_comments(id) ON DELETE CASCADE,
  body text CHECK(char_length(btrim(body)) BETWEEN 1 AND 1000),
  nonce uuid NOT NULL, sent_at timestamptz NOT NULL DEFAULT now(), UNIQUE(author,nonce)
);
CREATE INDEX IF NOT EXISTS sidewave_comment_threads ON sidewave_comments(episode,id DESC);
CREATE INDEX IF NOT EXISTS sidewave_comment_replies ON sidewave_comments(parent);
CREATE TABLE IF NOT EXISTS sidewave_likes (
  actor integer REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  comment_id integer REFERENCES sidewave_comments(id) ON DELETE CASCADE,
  PRIMARY KEY(actor,comment_id)
);
CREATE TABLE IF NOT EXISTS sidewave_alerts (
  id serial PRIMARY KEY,
  recipient integer NOT NULL REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  actor integer NOT NULL REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  kind text NOT NULL CHECK(kind IN ('follow','request','approved','message','like','reply')),
  ref integer, episode text, sent_at timestamptz NOT NULL DEFAULT now(), seen boolean NOT NULL DEFAULT false,
  CHECK(actor<>recipient)
);
CREATE INDEX IF NOT EXISTS sidewave_activity_by_listener ON sidewave_alerts(recipient,id DESC);
CREATE TABLE IF NOT EXISTS sidewave_reports (
  id serial PRIMARY KEY,
  reporter integer NOT NULL REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  subject integer NOT NULL REFERENCES sidewave_profiles(user_id) ON DELETE CASCADE,
  kind text NOT NULL CHECK(kind IN ('profile','comment','message')),
  ref integer NOT NULL, reason text NOT NULL, evidence text NOT NULL,
  status text NOT NULL DEFAULT 'open' CHECK(status IN ('open','reviewed','dismissed','removed')),
  reviewer integer REFERENCES users(id) ON DELETE SET NULL,
  reviewed_at timestamptz, sent_at timestamptz NOT NULL DEFAULT now(), CHECK(subject<>reporter)
);
CREATE UNIQUE INDEX IF NOT EXISTS sidewave_pending_reports ON sidewave_reports(reporter,kind,ref) WHERE status='open';
