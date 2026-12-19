-- Additive migration. Private listener JSON is intentionally independent.
CREATE TABLE IF NOT EXISTS sidewave_shared_playlists (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id integer NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name text NOT NULL CHECK (char_length(btrim(name)) BETWEEN 1 AND 60),
  revision integer NOT NULL DEFAULT 1 CHECK (revision > 0),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS sidewave_playlist_owner ON sidewave_shared_playlists(owner_id);
CREATE TABLE IF NOT EXISTS sidewave_playlist_members (
  playlist_id uuid NOT NULL REFERENCES sidewave_shared_playlists(id) ON DELETE CASCADE,
  user_id integer NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('editor','viewer')),
  PRIMARY KEY (playlist_id, user_id)
);
CREATE INDEX IF NOT EXISTS sidewave_playlist_listener ON sidewave_playlist_members(user_id);
CREATE TABLE IF NOT EXISTS sidewave_playlist_items (
  playlist_id uuid NOT NULL REFERENCES sidewave_shared_playlists(id) ON DELETE CASCADE,
  track_id text NOT NULL REFERENCES sidewave_tracks(id),
  position integer NOT NULL CHECK (position BETWEEN 0 AND 99),
  PRIMARY KEY (playlist_id, track_id),
  UNIQUE (playlist_id, position)
);
CREATE TABLE IF NOT EXISTS sidewave_playlist_invites (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  playlist_id uuid NOT NULL REFERENCES sidewave_shared_playlists(id) ON DELETE CASCADE,
  digest text NOT NULL UNIQUE,
  role text NOT NULL CHECK (role IN ('editor','viewer')),
  expires_at timestamptz NOT NULL DEFAULT (now() + interval '24 hours')
);
CREATE INDEX IF NOT EXISTS sidewave_playlist_pending ON sidewave_playlist_invites(playlist_id,expires_at);
