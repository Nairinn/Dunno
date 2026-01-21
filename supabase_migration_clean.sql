-- Drop existing tables if they exist (in correct order to respect foreign keys)
DROP TABLE IF EXISTS rides CASCADE;
DROP TABLE IF EXISTS drivers CASCADE;
DROP TABLE IF EXISTS profiles CASCADE;

-- Enable PostGIS extension for location-based queries
CREATE EXTENSION IF NOT EXISTS postgis;

-- Profiles table: stores user information for both riders and drivers
CREATE TABLE IF NOT EXISTS profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  user_id UUID,
  name VARCHAR(255) NOT NULL,
  phone VARCHAR(20),
  role VARCHAR(50) NOT NULL CHECK (role IN ('rider', 'driver')),
  rating DECIMAL(3, 2) DEFAULT 5.00,
  total_rides INTEGER DEFAULT 0,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Enable RLS on profiles
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;

-- Drivers table: extends profiles with driver-specific information
CREATE TABLE IF NOT EXISTS drivers (
  id UUID PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
  is_available BOOLEAN DEFAULT FALSE,
  location GEOGRAPHY(POINT, 4326),
  vehicle_type VARCHAR(100),
  license_plate VARCHAR(50),
  rating DECIMAL(3, 2) DEFAULT 5.00,
  total_rides INTEGER DEFAULT 0,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Enable RLS on drivers
ALTER TABLE drivers ENABLE ROW LEVEL SECURITY;

-- Create index on location for faster geographic queries
CREATE INDEX IF NOT EXISTS idx_drivers_location ON drivers USING GIST(location);

-- Rides table: tracks ride requests and their lifecycle
CREATE TABLE IF NOT EXISTS rides (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  rider_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  driver_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  status VARCHAR(50) NOT NULL DEFAULT 'searching' CHECK (status IN ('searching', 'accepted', 'ongoing', 'completed', 'cancelled')),
  pickup_location GEOGRAPHY(POINT, 4326) NOT NULL,
  destination_location GEOGRAPHY(POINT, 4326) NOT NULL,
  pickup_address VARCHAR(255),
  destination_address VARCHAR(255),
  estimated_fare DECIMAL(10, 2),
  actual_fare DECIMAL(10, 2),
  distance_km DECIMAL(8, 2),
  duration_minutes INTEGER,
  rating_by_rider INTEGER CHECK (rating_by_rider >= 1 AND rating_by_rider <= 5),
  rating_by_driver INTEGER CHECK (rating_by_driver >= 1 AND rating_by_driver <= 5),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  started_at TIMESTAMP,
  completed_at TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Enable RLS on rides
ALTER TABLE rides ENABLE ROW LEVEL SECURITY;

-- Create indexes on rides for common queries
CREATE INDEX IF NOT EXISTS idx_rides_rider_id ON rides(rider_id);
CREATE INDEX IF NOT EXISTS idx_rides_driver_id ON rides(driver_id);
CREATE INDEX IF NOT EXISTS idx_rides_status ON rides(status);
CREATE INDEX IF NOT EXISTS idx_rides_created_at ON rides(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_rides_pickup_location ON rides USING GIST(pickup_location);

-- RLS Policies for profiles table
CREATE POLICY "Users can view their own profile" ON profiles
  FOR SELECT USING (auth.uid() = id);

CREATE POLICY "Users can update their own profile" ON profiles
  FOR UPDATE USING (auth.uid() = id);

CREATE POLICY "Users can insert their own profile" ON profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

-- RLS Policies for drivers table
CREATE POLICY "Users can view driver profiles" ON drivers
  FOR SELECT USING (TRUE);

CREATE POLICY "Drivers can update their own profile" ON drivers
  FOR UPDATE USING (auth.uid() = id);

CREATE POLICY "Drivers can insert their own profile" ON drivers
  FOR INSERT WITH CHECK (auth.uid() = id);

-- RLS Policies for rides table
CREATE POLICY "Users can view their own rides" ON rides
  FOR SELECT USING (auth.uid() = rider_id OR auth.uid() = driver_id);

CREATE POLICY "Riders can create rides" ON rides
  FOR INSERT WITH CHECK (auth.uid() = rider_id);

CREATE POLICY "Drivers can update rides" ON rides
  FOR UPDATE USING (auth.uid() = driver_id OR auth.uid() = rider_id);

-- PostGIS RPC function to find nearby drivers
CREATE OR REPLACE FUNCTION get_nearby_drivers(
  user_location GEOGRAPHY,
  radius_meters FLOAT DEFAULT 5000
)
RETURNS TABLE (
  id UUID,
  name VARCHAR,
  is_available BOOLEAN,
  location GEOGRAPHY,
  rating DECIMAL,
  distance_meters FLOAT
) AS $$
BEGIN
  RETURN QUERY
  SELECT
    d.id,
    p.name,
    d.is_available,
    d.location,
    d.rating,
    ST_Distance(d.location, user_location)::FLOAT as distance_meters
  FROM drivers d
  JOIN profiles p ON d.id = p.id
  WHERE d.is_available = TRUE
    AND d.location IS NOT NULL
    AND ST_DWithin(d.location, user_location, radius_meters)
  ORDER BY distance_meters ASC;
END;
$$ LANGUAGE plpgsql;

-- Function to update driver location
CREATE OR REPLACE FUNCTION update_driver_location(
  driver_id UUID,
  latitude FLOAT,
  longitude FLOAT
)
RETURNS BOOLEAN AS $$
BEGIN
  UPDATE drivers
  SET 
    location = ST_Point(longitude, latitude)::GEOGRAPHY,
    updated_at = CURRENT_TIMESTAMP
  WHERE id = driver_id;
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql;
