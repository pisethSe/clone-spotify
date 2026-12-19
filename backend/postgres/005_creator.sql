-- A single transaction owns the playable asset and its access policy.
CREATE TABLE IF NOT EXISTS sidewave_clips (
  id serial PRIMARY KEY,
  owner integer NOT NULL REFERENCES users ON DELETE CASCADE,
  nonce uuid NOT NULL,
  fingerprint text NOT NULL,
  title text NOT NULL DEFAULT 'Untitled clip',
  caption text NOT NULL DEFAULT '',
  sticker text NOT NULL DEFAULT '',
  art integer NOT NULL DEFAULT 3 CHECK (art BETWEEN 0 AND 7),
  kind text NOT NULL CHECK (kind IN ('audio','video')),
  duration_ms integer NOT NULL CHECK (duration_ms BETWEEN 1 AND 90500),
  media bytea,
  state text NOT NULL DEFAULT 'draft' CHECK (state IN ('draft','published','removed','deleted')),
  audience text NOT NULL DEFAULT 'private' CHECK (audience IN ('private','followers','community')),
  revision integer NOT NULL DEFAULT 1,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (owner,nonce),
  CHECK ((state IN ('deleted','removed')) = (media IS NULL)),
  CHECK (state = 'published' OR audience = 'private')
);
-- Draft selections are non-destructive. Only publication replaces the asset.
ALTER TABLE sidewave_clips ADD COLUMN IF NOT EXISTS draft_start integer;
ALTER TABLE sidewave_clips ADD COLUMN IF NOT EXISTS draft_end integer;
ALTER TABLE sidewave_clips ADD COLUMN IF NOT EXISTS planned_audience text;
CREATE INDEX IF NOT EXISTS sidewave_creator_library ON sidewave_clips (owner,id DESC);
CREATE INDEX IF NOT EXISTS sidewave_clip_feed ON sidewave_clips (id DESC) WHERE state='published' AND audience<>'private';
CREATE TABLE IF NOT EXISTS sidewave_clip_reports (
  id serial PRIMARY KEY,
  clip integer NOT NULL REFERENCES sidewave_clips ON DELETE CASCADE,
  reporter integer NOT NULL REFERENCES users ON DELETE CASCADE,
  reason text NOT NULL CHECK (reason IN ('Spam','Harassment','Rights concern','Other')),
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open','dismissed','removed','deleted')),
  reviewer integer REFERENCES users ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  reviewed_at timestamptz
);
CREATE UNIQUE INDEX IF NOT EXISTS sidewave_open_clip_report ON sidewave_clip_reports (clip,reporter) WHERE status='open';
