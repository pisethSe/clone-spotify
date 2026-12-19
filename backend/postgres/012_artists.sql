-- Editorial data is independent of listener documents. Reruns preserve changes.
CREATE TABLE IF NOT EXISTS sidewave_artist_profiles (
  artist_id text PRIMARY KEY REFERENCES sidewave_artists ON DELETE CASCADE,
  verified boolean NOT NULL DEFAULT false
);
CREATE TABLE IF NOT EXISTS sidewave_release_dates (
  album_id text PRIMARY KEY REFERENCES sidewave_albums ON DELETE CASCADE,
  released_on date NOT NULL
);
CREATE INDEX IF NOT EXISTS sidewave_audience_opt_in ON sidewave_listener_state(user_id)
 WHERE data->'artistPrefs'->>'contribute'='true';
INSERT INTO sidewave_albums(id,title,artist_id,kind,color) VALUES
  ('past-midnight', 'Past Midnight', 'nova-lane', 'Album', '#9a95ef'),
  ('wood-and-water', 'Wood and Water', 'orchard-vale', 'Album', '#efb072'),
  ('halogen', 'Halogen', 'violet-relay', 'Album', '#5ab9dc'),
  ('salt-air', 'Salt Air', 'mare-sol', 'Album', '#e2d078'),
  ('night-routes', 'Night Routes', 'saint-static', 'Album', '#fb89ae'),
  ('still-life', 'Still Life', 'june-harbor', 'Album', '#53d8c8'),
  ('southbound', 'Southbound', 'west-of-arden', 'Album', '#ec8965'),
  ('in-the-round', 'In the Round', 'olive-coast', 'Album', '#daa567')
ON CONFLICT DO NOTHING;
INSERT INTO sidewave_tracks(id,album_id,title,genre,duration_ms,preview_path,track_number,sort_order,published) VALUES
  ('neon-rain', 'past-midnight', 'Neon Rain', 'Dream pop', 7262, '/_cdn/static/neon-rain.mp3', 1, 8, 'true'),
  ('slow-motion', 'past-midnight', 'Slow Motion', 'Dream pop', 7001, '/_cdn/static/slow-motion.mp3', 2, 9, 'true'),
  ('paper-maps', 'wood-and-water', 'Paper Maps', 'Indie folk', 8438, '/_cdn/static/paper-maps.mp3', 1, 10, 'true'),
  ('by-the-pines', 'wood-and-water', 'By the Pines', 'Indie folk', 8072, '/_cdn/static/by-the-pines.mp3', 2, 11, 'true'),
  ('prism-shift', 'halogen', 'Prism Shift', 'Electronic', 5930, '/_cdn/static/prism-shift.mp3', 1, 12, 'true'),
  ('afterimage', 'halogen', 'Afterimage', 'Electronic', 5747, '/_cdn/static/afterimage.mp3', 2, 13, 'true'),
  ('april-sun', 'salt-air', 'April Sun', 'R&B', 8647, '/_cdn/static/april-sun.mp3', 1, 14, 'true'),
  ('driftwood', 'salt-air', 'Driftwood', 'R&B', 8255, '/_cdn/static/driftwood.mp3', 2, 15, 'true'),
  ('block-seven', 'night-routes', 'Block Seven', 'Hip-hop', 7576, '/_cdn/static/block-seven.mp3', 1, 16, 'true'),
  ('turnstiles', 'night-routes', 'Turnstiles', 'Hip-hop', 7262, '/_cdn/static/turnstiles.mp3', 2, 17, 'true'),
  ('north-glass', 'still-life', 'North Glass', 'Ambient', 10057, '/_cdn/static/north-glass.mp3', 1, 18, 'true'),
  ('hush', 'still-life', 'Hush', 'Ambient', 9535, '/_cdn/static/hush.mp3', 2, 19, 'true'),
  ('cut-across', 'southbound', 'Cut Across', 'Alt rock', 6504, '/_cdn/static/cut-across.mp3', 1, 20, 'true'),
  ('loose-ends', 'southbound', 'Loose Ends', 'Alt rock', 6269, '/_cdn/static/loose-ends.mp3', 2, 21, 'true'),
  ('second-set', 'in-the-round', 'Second Set', 'Jazz', 7732, '/_cdn/static/second-set.mp3', 1, 22, 'true'),
  ('amber-room', 'in-the-round', 'Amber Room', 'Jazz', 7419, '/_cdn/static/amber-room.mp3', 2, 23, 'true')
ON CONFLICT DO NOTHING;
INSERT INTO sidewave_artist_profiles(artist_id,verified) VALUES
  ('nova-lane', 'true'),
  ('orchard-vale', 'true'),
  ('violet-relay', 'true'),
  ('mare-sol', 'true'),
  ('saint-static', 'false'),
  ('june-harbor', 'true'),
  ('west-of-arden', 'false'),
  ('olive-coast', 'true')
ON CONFLICT DO NOTHING;
INSERT INTO sidewave_release_dates(album_id,released_on) VALUES
  ('violet-skies', '2026-08-06'),
  ('past-midnight', '2026-12-15'),
  ('the-long-way', '2026-08-07'),
  ('wood-and-water', '2026-12-14'),
  ('glass-hours', '2026-08-08'),
  ('halogen', '2026-12-13'),
  ('soft-tides', '2026-08-09'),
  ('salt-air', '2026-12-12'),
  ('night-service', '2026-08-10'),
  ('night-routes', '2026-12-11'),
  ('open-window', '2026-08-11'),
  ('still-life', '2026-12-10'),
  ('after-the-bridge', '2026-08-12'),
  ('southbound', '2026-12-09'),
  ('blue-hour', '2026-08-13'),
  ('in-the-round', '2026-12-08')
ON CONFLICT DO NOTHING;
