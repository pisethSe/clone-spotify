-- Keep external URLs out of the API. An Apple token must match its track.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid = 'sidewave_tracks'::regclass
                 AND conname = 'sidewave_preview_source') THEN
    ALTER TABLE sidewave_tracks DROP CONSTRAINT IF EXISTS sidewave_tracks_preview_path_check;
    ALTER TABLE sidewave_tracks ADD CONSTRAINT sidewave_preview_source CHECK (
      preview_path ~ '^/_cdn/static/[a-zA-Z0-9_-]+[.]mp3$'
      OR (preview_path ~ '^apple:[0-9]+$' AND id = replace(preview_path, ':', '-'))
    );
  END IF;
END $$;
