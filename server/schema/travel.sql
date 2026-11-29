CREATE TABLE IF NOT EXISTS travel_bookings (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL,
  kind text NOT NULL CHECK (kind IN ('flight','hotel')),
  reference text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'confirmed',
  provider text NOT NULL DEFAULT 'sandbox',
  provider_ref text NOT NULL DEFAULT '',
  title text NOT NULL,
  subtitle text NOT NULL DEFAULT '',
  amount_kobo bigint NOT NULL,
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  ledger_ref text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS travel_bookings_user ON travel_bookings(user_id, created_at DESC);
