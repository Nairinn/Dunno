-- ============================================================
-- Migration: Add real-time ride tracking support
-- Run this in your Supabase SQL editor (Dashboard → SQL Editor)
-- ============================================================

-- 1. Add driver_accepted_at timestamp to rides
ALTER TABLE rides
  ADD COLUMN IF NOT EXISTS driver_accepted_at TIMESTAMPTZ;

-- 2. Add vehicle_color to drivers (used for "look for [color] [type]" message)
ALTER TABLE drivers
  ADD COLUMN IF NOT EXISTS vehicle_color TEXT;

-- 3. Update ride status constraint to allow 'driver_arrived'
--    (run only if you have an existing check constraint on status)
DO $$
BEGIN
  -- Drop old constraint if it exists with either common name
  BEGIN
    ALTER TABLE rides DROP CONSTRAINT rides_status_check;
  EXCEPTION WHEN undefined_object THEN NULL;
  END;

  BEGIN
    ALTER TABLE rides DROP CONSTRAINT check_ride_status;
  EXCEPTION WHEN undefined_object THEN NULL;
  END;

  -- Add updated constraint that includes driver_arrived
  ALTER TABLE rides ADD CONSTRAINT rides_status_check
    CHECK (status IN (
      'searching',
      'accepted',
      'driver_arrived',
      'ongoing',
      'completed',
      'cancelled'
    ));
END $$;

-- 4. Create or replace the driver location update RPC function
--    (uses PostGIS ST_SetSRID / ST_MakePoint)
CREATE OR REPLACE FUNCTION update_driver_location(
  driver_id   UUID,
  latitude    DOUBLE PRECISION,
  longitude   DOUBLE PRECISION
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  UPDATE drivers
  SET
    location   = ST_SetSRID(ST_MakePoint(longitude, latitude), 4326),
    updated_at = NOW()
  WHERE id = driver_id;
END;
$$;

-- 5. Enable realtime on drivers table (so location changes stream to clients)
--    Supabase requires the table to be added to the publication.
ALTER PUBLICATION supabase_realtime ADD TABLE drivers;

-- 6. (Optional) Index for faster location lookups
CREATE INDEX IF NOT EXISTS idx_drivers_location
  ON drivers USING gist(location);

CREATE INDEX IF NOT EXISTS idx_rides_status
  ON rides(status);

CREATE INDEX IF NOT EXISTS idx_rides_driver_id
  ON rides(driver_id);
