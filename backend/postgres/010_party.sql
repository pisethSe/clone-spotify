-- Each occurrence has an identity even when the same recording is queued twice.
ALTER TABLE sidewave_rooms ADD COLUMN IF NOT EXISTS entry_ids jsonb NOT NULL DEFAULT '[]';
ALTER TABLE sidewave_participants
  ADD COLUMN IF NOT EXISTS votes jsonb NOT NULL DEFAULT '[]',
  ADD COLUMN IF NOT EXISTS reaction text CHECK (reaction IN ('heart','fire','clap','note')),
  ADD COLUMN IF NOT EXISTS reacted_at timestamptz,
  ADD COLUMN IF NOT EXISTS offer uuid REFERENCES sidewave_shared_playlists(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS offer_role text CHECK (offer_role IN ('viewer','editor'));
-- A new opt-in starts a new visibility window. No historical backfill.
ALTER TABLE sidewave_profiles ADD COLUMN IF NOT EXISTS share_plays_since timestamptz;
