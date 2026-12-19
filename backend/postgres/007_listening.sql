CREATE TABLE IF NOT EXISTS sidewave_devices (
 owner integer REFERENCES users ON DELETE CASCADE,
 id uuid NOT NULL,
 label text NOT NULL CHECK (char_length(btrim(label)) BETWEEN 1 AND 40),
 alerts boolean NOT NULL DEFAULT false,
 seen timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(owner,id)
);
CREATE TABLE IF NOT EXISTS sidewave_downloads (
 owner integer NOT NULL, device uuid NOT NULL,
 track text REFERENCES sidewave_tracks ON DELETE CASCADE,
 expires timestamptz NOT NULL,
 PRIMARY KEY(owner,device,track),
 FOREIGN KEY(owner,device) REFERENCES sidewave_devices ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS sidewave_rooms (
 id uuid PRIMARY KEY, code text UNIQUE NOT NULL,
 host integer NOT NULL REFERENCES users ON DELETE CASCADE,
 queue jsonb NOT NULL CHECK(jsonb_typeof(queue)='array' AND jsonb_array_length(queue) BETWEEN 1 AND 40),
 current_index integer NOT NULL DEFAULT 0,
 offset_ms integer NOT NULL DEFAULT 0,
 playing boolean NOT NULL DEFAULT false, anchor timestamptz NOT NULL DEFAULT now(),
 revision integer NOT NULL DEFAULT 1,
 touched timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS sidewave_rooms_active ON sidewave_rooms(touched);
CREATE TABLE IF NOT EXISTS sidewave_participants (
 listener integer PRIMARY KEY REFERENCES users ON DELETE CASCADE,
 room uuid NOT NULL REFERENCES sidewave_rooms ON DELETE CASCADE,
 joined timestamptz NOT NULL DEFAULT now(), seen timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS sidewave_room_participants ON sidewave_participants(room,joined);
