-- One normalized search document per published track. Substring searches use
-- the trigram index without changing what a one-character query means.
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE TABLE IF NOT EXISTS sidewave_track_search (
  track_id text PRIMARY KEY REFERENCES sidewave_tracks(id) ON DELETE CASCADE ON UPDATE CASCADE,
  terms text NOT NULL
);
CREATE INDEX IF NOT EXISTS sidewave_search_trigrams ON sidewave_track_search USING gin (terms gin_trgm_ops);

CREATE OR REPLACE VIEW sidewave_search_source AS
SELECT t.id AS track_id,
  lower(regexp_replace(normalize(concat_ws(' ', t.title, s.name, a.title, t.genre), NFD),
                       U&'[\0300-\036f]', '', 'g')) AS terms
FROM sidewave_tracks t JOIN sidewave_albums a ON t.album_id = a.id
JOIN sidewave_artists s ON a.artist_id = s.id WHERE t.published;

CREATE OR REPLACE FUNCTION sidewave_refresh_search() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE affected text[];
BEGIN
  IF TG_TABLE_NAME = 'sidewave_tracks' THEN
    affected := ARRAY[NEW.id];
  ELSIF TG_TABLE_NAME = 'sidewave_albums' THEN
    SELECT array_agg(id) INTO affected FROM sidewave_tracks WHERE album_id = NEW.id;
  ELSE
    SELECT array_agg(t.id) INTO affected FROM sidewave_tracks t
      JOIN sidewave_albums a ON t.album_id=a.id WHERE a.artist_id=NEW.id;
  END IF;
  DELETE FROM sidewave_track_search WHERE track_id=ANY(affected);
  INSERT INTO sidewave_track_search SELECT * FROM sidewave_search_source WHERE track_id=ANY(affected)
    ON CONFLICT (track_id) DO UPDATE SET terms=excluded.terms;
  RETURN NEW;
END $$;

CREATE OR REPLACE TRIGGER sidewave_track_changed AFTER INSERT OR UPDATE OF title, album_id, genre, published
  ON sidewave_tracks FOR EACH ROW EXECUTE FUNCTION sidewave_refresh_search();
CREATE OR REPLACE TRIGGER sidewave_album_changed AFTER UPDATE OF title, artist_id
  ON sidewave_albums FOR EACH ROW EXECUTE FUNCTION sidewave_refresh_search();
CREATE OR REPLACE TRIGGER sidewave_artist_changed AFTER UPDATE OF name
  ON sidewave_artists FOR EACH ROW EXECUTE FUNCTION sidewave_refresh_search();

INSERT INTO sidewave_track_search SELECT * FROM sidewave_search_source
  ON CONFLICT (track_id) DO UPDATE SET terms=excluded.terms
  WHERE sidewave_track_search.terms IS DISTINCT FROM excluded.terms;

-- Only listeners who opt in and select a public track can contribute.
CREATE INDEX IF NOT EXISTS sidewave_search_contributors ON sidewave_listener_state (user_id)
  WHERE data->'searchActivity'->>'enabled' = 'true';
