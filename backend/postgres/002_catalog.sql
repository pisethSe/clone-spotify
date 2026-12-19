-- Additive seed. Existing editorial changes survive reruns.
CREATE TABLE IF NOT EXISTS sidewave_artists (
  id text PRIMARY KEY CHECK (id ~ '^[a-z0-9-]{1,120}$'),
  name text NOT NULL CHECK (length(name) BETWEEN 1 AND 120),
  initials text NOT NULL, bio text NOT NULL, genre text NOT NULL,
  color text NOT NULL CHECK (color ~ '^#[0-9a-fA-F]{6}$')
);
CREATE TABLE IF NOT EXISTS sidewave_albums (
  id text PRIMARY KEY CHECK (id ~ '^[a-z0-9-]{1,120}$'),
  artist_id text NOT NULL REFERENCES sidewave_artists(id),
  title text NOT NULL CHECK (length(title) BETWEEN 1 AND 120),
  kind text NOT NULL CHECK (kind IN ('Single','EP','Album')),
  color text NOT NULL CHECK (color ~ '^#[0-9a-fA-F]{6}$')
);
CREATE TABLE IF NOT EXISTS sidewave_tracks (
  id text PRIMARY KEY CHECK (id ~ '^[a-z0-9-]{1,120}$'),
  album_id text NOT NULL REFERENCES sidewave_albums(id),
  title text NOT NULL CHECK (length(title) BETWEEN 1 AND 120),
  genre text NOT NULL,
  duration_ms integer NOT NULL CHECK(duration_ms BETWEEN 1 AND 86400000),
  preview_path text NOT NULL CHECK (preview_path ~ '^/_cdn/static/[a-zA-Z0-9_-]+[.]mp3$'),
  track_number integer NOT NULL CHECK(track_number>0),
  sort_order integer NOT NULL, published boolean NOT NULL DEFAULT false,
  UNIQUE(album_id,track_number)
);
CREATE INDEX IF NOT EXISTS sidewave_albums_by_artist ON sidewave_albums(artist_id);
CREATE INDEX IF NOT EXISTS sidewave_tracks_visible ON sidewave_tracks(sort_order,id) WHERE published;
CREATE INDEX IF NOT EXISTS sidewave_tracks_genre ON sidewave_tracks(lower(genre)) WHERE published;

INSERT INTO sidewave_artists(id,name,initials,bio,genre,color) VALUES
  ('nova-lane', 'Nova Lane', 'NL', 'Nova Lane writes dream pop with hazy synth tones and unhurried melodies. Violet Skies introduces the soft-focus sound of the project.', 'Dream pop', '#d9bdfe'),
  ('orchard-vale', 'Orchard Vale', 'OV', 'Orchard Vale makes indie folk about long drives and familiar places. The Long Way is a song about taking time to find the right words.', 'Indie folk', '#f4d498'),
  ('saint-static', 'Saint Static', 'SS', 'Saint Static builds hip-hop around spare drum patterns and late-night sketches. Night Service takes its name from the last buses running across town.', 'Hip-hop', '#f0afcb'),
  ('mare-sol', 'Maré Sol', 'MS', 'Maré Sol makes mellow R&B with an ear for space and rhythm. Soft Tides began with a chord progression the artist kept returning to after sundown.', 'R&B', '#d9e8a8'),
  ('violet-relay', 'Violet Relay', 'VR', 'Violet Relay makes electronic music from repeating patterns that shift a little at a time. Glass Hours started as two loops played at different speeds.', 'Electronic', '#b8ceff'),
  ('west-of-arden', 'West of Arden', 'WA', 'West of Arden writes alternative rock about places that change while you are away. After the Bridge takes its title from a shortcut that became the long way home.', 'Alt rock', '#f5b4a3'),
  ('olive-coast', 'Olive Coast', 'OC', 'Olive Coast is a small jazz project built around short melodies and room to improvise. Blue Hour was written with the quiet first set of an evening in mind.', 'Jazz', '#f2de92'),
  ('june-harbor', 'June Harbor', 'JH', 'June Harbor makes ambient pieces that leave room for the sounds around you. Open Window is a study in holding a note long enough to hear it change.', 'Ambient', '#ace1d5')
ON CONFLICT (id) DO NOTHING;

INSERT INTO sidewave_albums(id,title,artist_id,kind,color) VALUES
  ('violet-skies', 'Violet Skies', 'nova-lane', 'Single', '#d9bdfe'),
  ('the-long-way', 'The Long Way', 'orchard-vale', 'Single', '#f4d498'),
  ('glass-hours', 'Glass Hours', 'violet-relay', 'Single', '#b8ceff'),
  ('soft-tides', 'Soft Tides', 'mare-sol', 'Single', '#d9e8a8'),
  ('night-service', 'Night Service', 'saint-static', 'Single', '#f0afcb'),
  ('open-window', 'Open Window', 'june-harbor', 'Single', '#ace1d5'),
  ('after-the-bridge', 'After the Bridge', 'west-of-arden', 'Single', '#f5b4a3'),
  ('blue-hour', 'Blue Hour', 'olive-coast', 'Single', '#f2de92')
ON CONFLICT (id) DO NOTHING;

INSERT INTO sidewave_tracks(id,album_id,title,genre,duration_ms,preview_path,track_number,sort_order,published) VALUES
  ('violet-skies', 'violet-skies', 'Violet Skies', 'Dream pop', 5825, '/_cdn/static/a063b607-7214-4fe2-9e04-df02ab6297ef-sidewave-preview-violet-skies.mp3', 1, 0, 'true'),
  ('the-long-way', 'the-long-way', 'The Long Way', 'Indie folk', 6452, '/_cdn/static/cb634caf-b1e1-423d-92cf-09306d6321ff-sidewave-preview-the-long-way.mp3', 1, 1, 'true'),
  ('glass-hours', 'glass-hours', 'Glass Hours', 'Electronic', 4702, '/_cdn/static/f7456897-715c-4d0c-aa55-70d85f187941-sidewave-preview-glass-hours.mp3', 1, 2, 'true'),
  ('soft-tides', 'soft-tides', 'Soft Tides', 'R&B', 6792, '/_cdn/static/09ddffbf-05fa-43f4-8ed7-a065d787384b-sidewave-preview-soft-tides.mp3', 1, 3, 'true'),
  ('night-service', 'night-service', 'Night Service', 'Hip-hop', 5172, '/_cdn/static/89c929e0-805a-4f7c-a579-5118e89f3377-sidewave-preview-night-service.mp3', 1, 4, 'true'),
  ('open-window', 'open-window', 'Open Window', 'Ambient', 8229, '/_cdn/static/ad4e5045-93bd-4130-9358-8fc88084a320-sidewave-preview-open-window.mp3', 1, 5, 'true'),
  ('after-the-bridge', 'after-the-bridge', 'After the Bridge', 'Alt rock', 6139, '/_cdn/static/34dd3c0e-ef7b-4019-a4d3-528b4c76aa51-sidewave-preview-after-the-bridge.mp3', 1, 6, 'true'),
  ('blue-hour', 'blue-hour', 'Blue Hour', 'Jazz', 7105, '/_cdn/static/2dc0a791-edd0-46d1-adb9-92b26d68f90c-sidewave-preview-blue-hour.mp3', 1, 7, 'true')
ON CONFLICT (id) DO NOTHING;
