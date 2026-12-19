CREATE TABLE IF NOT EXISTS sidewave_feedback (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id integer NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  request_id uuid NOT NULL,
  category text NOT NULL CHECK (category IN ('Search','Library','Player','Other')),
  message text NOT NULL CHECK (char_length(btrim(message)) BETWEEN 1 AND 1000),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, request_id)
);
CREATE INDEX IF NOT EXISTS sidewave_feedback_created_at_idx ON sidewave_feedback(created_at DESC);
