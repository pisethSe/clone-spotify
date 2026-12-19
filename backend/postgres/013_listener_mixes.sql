-- A featured mix is a deliberate snapshot. No reference to a private playlist.
CREATE TABLE IF NOT EXISTS sidewave_listener_mixes (
  listener integer PRIMARY KEY REFERENCES sidewave_profiles ON DELETE CASCADE,
  title text NOT NULL CHECK(char_length(btrim(title)) BETWEEN 1 AND 60),
  tracks text[] NOT NULL CHECK(cardinality(tracks) BETWEEN 1 AND 12),
  revision integer NOT NULL DEFAULT 1,
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE SEQUENCE IF NOT EXISTS sidewave_mix_version;
CREATE TABLE IF NOT EXISTS sidewave_mix_hearts (
  actor integer REFERENCES sidewave_profiles ON DELETE CASCADE,
  listener integer REFERENCES sidewave_listener_mixes ON DELETE CASCADE,
  PRIMARY KEY(actor,listener), CHECK(actor<>listener)
);
CREATE INDEX IF NOT EXISTS sidewave_mix_fans ON sidewave_mix_hearts(listener);
CREATE TABLE IF NOT EXISTS sidewave_friend_invites (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  playlist uuid NOT NULL REFERENCES sidewave_shared_playlists ON DELETE CASCADE,
  sender integer NOT NULL REFERENCES sidewave_profiles ON DELETE CASCADE,
  recipient integer NOT NULL REFERENCES sidewave_profiles ON DELETE CASCADE,
  role text NOT NULL CHECK(role IN ('viewer','editor')),
  expires timestamptz NOT NULL DEFAULT now()+interval '24 hours',
  UNIQUE(playlist,recipient), CHECK(sender<>recipient)
);
CREATE INDEX IF NOT EXISTS sidewave_invite_recipient ON sidewave_friend_invites(recipient,expires);
CREATE INDEX IF NOT EXISTS sidewave_invite_sender ON sidewave_friend_invites(sender,expires);
