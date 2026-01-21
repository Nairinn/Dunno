# Architecture Overview - Ride-Sharing MVP

## System Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                     FLUTTER MOBILE APP                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                   │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │                    UI LAYER (Widgets)                    │   │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │   │
│  │  │ Rider Screen │  │ Driver Screen│  │ Map Screen  │   │   │
│  │  └──────────────┘  └──────────────┘  └──────────────┘   │   │
│  └──────────────────────────────────────────────────────────┘   │
│                              ↓                                    │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │           STATE MANAGEMENT (Riverpod)                    │   │
│  │  ┌────────────────────────────────────────────────────┐  │   │
│  │  │ FutureProviders │ StreamProviders │ StateNotifiers│  │   │
│  │  │ - userProfile   │ - rideStatus    │ - currentRide│  │   │
│  │  │ - driverProfile │ - driverLoc     │ - availability
│  │  │ - nearbyDrivers │ - driverRides   │              │  │   │
│  │  │ - rideHistory   │ - riderRides    │              │  │   │
│  │  └────────────────────────────────────────────────────┘  │   │
│  └──────────────────────────────────────────────────────────┘   │
│                              ↓                                    │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │         DATA MODELS (Dart Classes)                       │   │
│  │  ┌──────────────┐  ┌──────────┐  ┌──────────────────┐   │   │
│  │  │ UserRole     │  │  Driver  │  │      Ride        │   │   │
│  │  │ - rider      │  │  - id    │  │  - id            │   │   │
│  │  │ - driver     │  │  - name  │  │  - status        │   │   │
│  │  └──────────────┘  │  - location
│  │                    │  - rating  │  │  - locations     │   │   │
│  │                    └──────────┘  │  - fare          │   │   │
│  │                                  └──────────────────┘   │   │
│  └──────────────────────────────────────────────────────────┘   │
│                              ↓                                    │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │       SUPABASE SERVICE (Database Layer)                  │   │
│  │  ┌────────────────────────────────────────────────────┐  │   │
│  │  │ Profiles  │ Drivers  │ Rides  │ Streams │ RPC Calls
│  │  └────────────────────────────────────────────────────┘  │   │
│  └──────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                  SUPABASE BACKEND (PostgreSQL)                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                   │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │              DATABASE TABLES                             │   │
│  │  ┌────────────────┐  ┌─────────────┐  ┌─────────────┐   │   │
│  │  │  profiles      │  │  drivers    │  │  rides      │   │   │
│  │  │  - id (PK)     │  │  - id (FK)  │  │  - id (PK)  │   │   │
│  │  │  - full_name   │  │  - location │  │  - rider_id │   │   │
│  │  │  - role        │  │  - is_avail │  │  - driver_id│   │   │
│  │  │  - timestamps  │  │  - rating   │  │  - status   │   │   │
│  │  └────────────────┘  └─────────────┘  │  - locations│   │   │
│  │                                        │  - fares    │   │   │
│  │                                        └─────────────┘   │   │
│  └──────────────────────────────────────────────────────────┘   │
│                              ↓                                    │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │              POSTGIS & RPC FUNCTIONS                     │   │
│  │  ┌────────────────────────────────────────────────────┐  │   │
│  │  │ get_nearby_drivers()    - Find drivers by distance│  │   │
│  │  │ update_driver_location()- Update driver location  │  │   │
│  │  └────────────────────────────────────────────────────┘  │   │
│  └──────────────────────────────────────────────────────────┘   │
│                              ↓                                    │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │            ROW LEVEL SECURITY (RLS)                      │   │
│  │  ┌────────────────────────────────────────────────────┐  │   │
│  │  │ profiles   - Users see only their own profile    │  │   │
│  │  │ drivers    - Public read, private write           │  │   │
│  │  │ rides      - Users see only their assigned rides │  │   │
│  │  └────────────────────────────────────────────────────┘  │   │
│  └──────────────────────────────────────────────────────────┘   │
│                                                                   │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │            REALTIME SUBSCRIPTIONS (WebSocket)            │   │
│  │  Streams ride updates, location changes, status changes │   │
│  └──────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

## Data Flow Diagrams

### 1. Rider Requesting a Ride

```
┌─────────────────────────────────────────────────────────────┐
│                    RIDER APP UI                              │
│  Shows map with pickup/destination locations                │
└────────────────────┬────────────────────────────────────────┘
                     │ User taps "Request Ride"
                     ↓
┌─────────────────────────────────────────────────────────────┐
│            CurrentRideNotifier.requestRide()                │
│  - Validates locations                                       │
│  - Calls SupabaseService.requestRide()                      │
│  - Subscribes to streamRideStatus()                         │
└────────────────────┬────────────────────────────────────────┘
                     │
                     ↓
┌─────────────────────────────────────────────────────────────┐
│         SupabaseService.requestRide()                        │
│  INSERT INTO rides (rider_id, locations, status='searching')
└────────────────────┬────────────────────────────────────────┘
                     │
                     ↓
┌─────────────────────────────────────────────────────────────┐
│         Supabase Database                                    │
│  Ride created with status='searching'                       │
│  RLS allows only rider and assigned driver to see ride      │
└────────────────────┬────────────────────────────────────────┘
                     │
                     ↓ Real-time stream
┌─────────────────────────────────────────────────────────────┐
│         Driver App (Listening)                               │
│  streamDriverRides() receives new ride notification         │
│  Shows available ride to nearby drivers                     │
└─────────────────────────────────────────────────────────────┘
```

### 2. Finding Nearby Drivers

```
┌─────────────────────────────────────────────────────────────┐
│              RIDER UI                                         │
│  User location tracked via GPS                              │
└────────────────────┬────────────────────────────────────────┘
                     │
                     ↓ nearbyDriversProvider({location, radius})
┌─────────────────────────────────────────────────────────────┐
│       SupabaseService.getNearbyDrivers()                    │
│  Calls RPC: get_nearby_drivers()                            │
└────────────────────┬────────────────────────────────────────┘
                     │
                     ↓
┌─────────────────────────────────────────────────────────────┐
│       Supabase PostgreSQL + PostGIS                          │
│  SELECT d.* FROM drivers d                                  │
│  WHERE ST_DWithin(d.location, user_location, radius)       │
│    AND d.is_available = TRUE                                │
│  ORDER BY ST_Distance(d.location, user_location)           │
└────────────────────┬────────────────────────────────────────┘
                     │ Returns List<Driver>
                     ↓
┌─────────────────────────────────────────────────────────────┐
│         Driver.fromJson() parsing                            │
│  Converts PostGIS POINT to LatLng                           │
│  Calculates distance_meters                                 │
└────────────────────┬────────────────────────────────────────┘
                     │
                     ↓
┌─────────────────────────────────────────────────────────────┐
│              RIDER UI                                         │
│  Displays list of nearby drivers with ratings               │
│  Shows driver distance and vehicle type                     │
└─────────────────────────────────────────────────────────────┘
```

### 3. Real-Time Ride Tracking

```
RIDER SIDE                          DRIVER SIDE
─────────────────────────────────────────────────

User opens ride tracking      Receives notification
│                             │
↓                             ↓
rideStatusStreamProvider()   driverLocationService
   │                            (updates location every 5s)
   │                            │
   ↓                            ↓
Supabase.streamRideStatus()   updateDriverLocation()
   │                            │
   │ ← PostGIS POINT location ← │
   │                            │
   ↓                            ↓
GoogleMap shows driver    GoogleMap shows ride
location marker            details/requests
   │                            │
   │ ← Real-time stream ← │ ← Real-time stream ←│
   │                            │
   ↓                            ↓
UI updates when driver    Status updates when
moves or accepts           rider/driver updates
```

## Key Design Patterns

### 1. Singleton Pattern (SupabaseService)

```dart
// Ensure single database connection instance
class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  
  factory SupabaseService() => _instance;
  
  SupabaseService._internal();
}
```

**Benefits:**
- Single database connection
- Centralized state
- Easy to access from anywhere

### 2. StateNotifier Pattern (CurrentRideNotifier)

```dart
class CurrentRideNotifier extends StateNotifier<AsyncValue<Ride?>> {
  Future<void> requestRide(...) async {
    state = const AsyncValue.loading();
    try {
      final ride = await _supabaseService.requestRide(...);
      state = AsyncValue.data(ride);
      _listenToRideUpdates(ride.id); // Auto-subscribe
    } catch (e) {
      state = AsyncValue.error(e, stack);
    }
  }
}
```

**Benefits:**
- Encapsulates ride operations
- Automatic error handling
- Easy async/await management

### 3. Factory Constructor Pattern (Models)

```dart
class Ride {
  const Ride({...});
  
  factory Ride.fromJson(Map<String, dynamic> json) {
    // Parse PostGIS POINT format
    // Convert timestamps
    // Handle null values
  }
  
  Map<String, dynamic> toJson() {
    // Convert LatLng to PostGIS POINT
    // Convert DateTime to ISO string
  }
}
```

**Benefits:**
- Type-safe serialization
- Handles complex data types (LatLng, DateTime)
- Easy API integration

### 4. Provider Pattern (Riverpod)

```dart
// FutureProvider - one-time fetch
final driverProfileProvider = 
  FutureProvider.family<Driver?, String>(...);

// StreamProvider - real-time updates
final rideStatusStreamProvider = 
  StreamProvider.family<Ride?, String>(...);

// StateNotifierProvider - complex state management
final currentRideProvider = 
  StateNotifierProvider<CurrentRideNotifier, AsyncValue<Ride?>>(...);
```

**Benefits:**
- Reactive data binding
- Automatic caching
- Dependency management
- Easy testing

## Real-Time Architecture

### WebSocket Connection (Supabase Realtime)

```
┌─────────────────────────────────┐
│  Flutter App                     │
│  WebSocket connection            │
└────────────────┬────────────────┘
                 │
                 ↓ (persistent connection)
┌─────────────────────────────────┐
│  Supabase Realtime Server        │
│  (PostgreSQL physical replication│
│   layer)                          │
└────────────────┬────────────────┘
                 │
                 ↓
┌─────────────────────────────────┐
│  PostgreSQL Database             │
│  LISTEN on channel changes       │
└─────────────────────────────────┘
```

### Stream Subscription Lifecycle

```
CREATE Stream
     │
     ├─ On subscribe
     │   └─ Send initial query
     │       └─ Return current data
     │
     ├─ Listen for changes
     │   ├─ INSERT → Send new row
     │   ├─ UPDATE → Send updated row
     │   └─ DELETE → Send deleted row
     │
     └─ On error/unsubscribe
         └─ Close connection
```

## PostGIS Integration

### Location Storage

```sql
-- Store location as geography (more accurate for real-world distances)
ALTER TABLE drivers ADD COLUMN location GEOGRAPHY(POINT, 4326);

-- Create index for fast spatial queries
CREATE INDEX idx_drivers_location ON drivers USING GIST(location);
```

### Distance Calculation

```sql
-- Get distance in meters between two points
SELECT ST_Distance(
  location,
  'POINT(-74.0060 40.7128)'::geography
) as distance_meters
FROM drivers;

-- Find points within radius
SELECT * FROM drivers
WHERE ST_DWithin(
  location,
  'POINT(-74.0060 40.7128)'::geography,
  5000 -- 5km radius
);
```

### RPC Function Example

```sql
CREATE OR REPLACE FUNCTION get_nearby_drivers(
  user_location GEOGRAPHY,
  radius_meters FLOAT DEFAULT 5000
)
RETURNS TABLE (...)
AS $$ ... $$ LANGUAGE plpgsql;
```

## Data Consistency

### Transaction Flow

```
1. Ride Request
   ├─ INSERT ride (status='searching')
   └─ CREATE notification for drivers

2. Driver Accepts
   ├─ UPDATE ride (driver_id, status='accepted')
   ├─ UPDATE driver (is_available=FALSE)
   └─ NOTIFY rider

3. Ride Ongoing
   ├─ UPDATE ride (status='ongoing')
   ├─ UPDATE driver (location) - frequently
   └─ STREAM location updates

4. Ride Completed
   ├─ UPDATE ride (status='completed', fare)
   ├─ UPDATE driver (is_available=TRUE, total_rides++)
   └─ Allow rating submission
```

### Conflict Resolution

- **Location Conflicts**: Last-write-wins (driver updates frequently)
- **Ride Status**: Immutable progression (searching→accepted→ongoing→completed)
- **Concurrent Requests**: Each driver gets unique ride (driver_id unique constraint on status check)

## Performance Optimization

### Indexing Strategy

```sql
-- Frequently filtered columns
CREATE INDEX idx_rides_status ON rides(status);
CREATE INDEX idx_rides_rider_id ON rides(rider_id);
CREATE INDEX idx_rides_driver_id ON rides(driver_id);

-- Frequently sorted
CREATE INDEX idx_rides_created_at ON rides(created_at DESC);

-- Geographic queries
CREATE INDEX idx_drivers_location ON drivers USING GIST(location);
```

### Query Optimization

```dart
// BAD: Fetches all rides
final rides = await supabase.from('rides').select();

// GOOD: Filters on server
final rides = await supabase
  .from('rides')
  .select()
  .eq('rider_id', userId)
  .order('created_at', ascending: false)
  .limit(10);
```

### Caching Strategy

```dart
// Riverpod automatically caches
final driverProfile = ref.watch(driverProfileProvider(driverId));
// Cached until driverId changes or manually invalidated

// Manual cache invalidation
ref.invalidate(driverProfileProvider(driverId));
```

## Security Model

### Authentication Flow

```
1. User signs up/in (Firebase/Supabase Auth)
2. Receives JWT token
3. All database requests include JWT
4. Supabase validates JWT
5. RLS policies check user identity
```

### Row Level Security (RLS)

```sql
-- Users can only see their own rides
CREATE POLICY "Users can view their own rides" ON rides
  FOR SELECT USING (auth.uid() = rider_id OR auth.uid() = driver_id);

-- Drivers can only update their own location
CREATE POLICY "Drivers can update their own profile" ON drivers
  FOR UPDATE USING (auth.uid() = id);
```

## Scalability Considerations

### Horizontal Scaling

- **Read Replicas**: Add read replicas for reporting queries
- **Sharding**: Shard by city/region for multi-tenant scaling
- **Caching**: Redis for frequently accessed data (driver availability)

### Vertical Optimization

- **Connection Pooling**: Use Supabase connection pooler
- **Query Optimization**: Proper indexing and EXPLAIN ANALYZE
- **Batch Operations**: Group updates when possible

### Load Distribution

```
Users
 │
 ├─ Rider requests (frequent)
 │   └─ Index on rider_id, status
 │
 ├─ Driver location updates (frequent)
 │   └─ Index on driver_id, location
 │
 └─ History queries (background)
     └─ Index on created_at DESC
```

## Error Handling & Monitoring

### Error Categories

```dart
// Network errors - retry with exponential backoff
// RLS policy violations - check authentication
// PostGIS errors - validate location data
// Concurrent write conflicts - implement retry logic
```

### Monitoring Points

```
- API response times
- PostGIS query performance
- Stream subscription health
- Error rates by endpoint
- Active driver/rider counts
```

## Future Enhancements

1. **Payment Integration**: Stripe/PayPal integration
2. **Chat System**: Real-time messaging between rider/driver
3. **Analytics**: Trip analytics dashboard
4. **ML Matching**: ML-based driver matching algorithm
5. **Surge Pricing**: Dynamic pricing based on demand
6. **Multi-city**: Support multiple cities with local RLS
