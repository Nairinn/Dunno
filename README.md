# Ride-Sharing MVP - Flutter & Supabase

A complete Flutter MVP for a ride-sharing application with real-time location tracking, driver matching, and PostGIS integration.

## Project Structure

```
lib/
├── models/
│   ├── user_role.dart          # User role enum (rider/driver)
│   ├── driver.dart             # Driver model with location
│   └── ride.dart               # Ride model with status tracking
├── services/
│   └── supabase_service.dart   # Supabase database service
└── providers/
    └── ride_providers.dart     # Riverpod state management
```

## Database Schema

### Key Tables

- **profiles**: User information (id, full_name, role)
- **drivers**: Driver-specific data with PostGIS location
- **rides**: Ride requests with geography columns

### Key Features

- PostGIS POINT geometry for location data
- RLS (Row Level Security) for data privacy
- Real-time stream support via Supabase
- Custom RPC functions for geographic queries

## Core Components

### 1. Models (`lib/models/`)

#### UserRole (user_role.dart)
```dart
enum UserRole { rider, driver }
```
- Type-safe role management
- fromString() for parsing
- toJson() for serialization

#### Driver (driver.dart)
- Full driver profile with vehicle info
- LatLng location support
- Rating and ride count tracking
- fromJson/toJson for API integration

#### Ride (ride.dart)
- Complete ride lifecycle tracking
- Status enum: searching → accepted → ongoing → completed/cancelled
- Location data as LatLng
- Rating support from both parties

### 2. Database Service (lib/services/supabase_service.dart)

**Singleton pattern** for centralized database access.

#### Profile Operations
```dart
createUserProfile(userId, fullName, role)
getUserProfile(userId)
updateUserProfile(userId, fullName)
```

#### Driver Operations
```dart
registerDriver(driverId, vehicleType, licensePlate)
getDriverProfile(driverId)
updateDriverAvailability(driverId, isAvailable)
updateDriverLocation(driverId, newLocation)          // Uses RPC
getNearbyDrivers(location, radiusInMeters)           // Uses PostGIS RPC
getAvailableDrivers()
```

#### Ride Operations
```dart
requestRide(riderId, pickupLocation, destinationLocation)
getRideDetails(rideId)
acceptRide(rideId, driverId)
updateRideStatus(rideId, status)
cancelRide(rideId)
getRideHistory(userId)
rateRide(rideId, rating, byDriver)
```

#### Real-Time Streams
```dart
streamRideStatus(rideId)              // Live ride updates
streamDriverLocation(driverId)        // Live driver location
streamDriverRides(driverId)           // Driver's active rides
streamRiderRides(riderId)             // Rider's active rides
```

### 3. State Management (lib/providers/ride_providers.dart)

Built with **Flutter Riverpod** for reactive state management.

#### Providers

**Singleton Providers:**
- `supabaseServiceProvider` - Service instance
- `currentUserProvider` - Authenticated user

**Profile Providers:**
- `userProfileProvider(userId)` - User profile data
- `userRoleProvider(userId)` - User role (rider/driver)

**Driver Providers:**
- `driverProfileProvider(driverId)` - Driver details
- `nearbyDriversProvider(location, radius)` - Nearby available drivers
- `availableDriversProvider` - All available drivers
- `driverAvailabilityProvider` - Toggle driver availability

**Ride Providers:**
- `currentRideProvider` - Current ride tracking (StateNotifier)
- `rideStatusStreamProvider(rideId)` - Real-time ride status
- `driverLocationStreamProvider(driverId)` - Real-time driver location
- `driverRidesStreamProvider(driverId)` - Driver's active rides
- `riderRidesStreamProvider(riderId)` - Rider's active rides
- `rideHistoryProvider(userId)` - User's ride history

#### State Notifiers

**CurrentRideNotifier:**
- `requestRide()` - Create new ride request
- `acceptRide()` - Driver accepts ride
- `updateRideStatus()` - Update ride status
- `cancelRide()` - Cancel active ride
- `rateRide()` - Rate completed ride
- Auto-subscribes to real-time updates

**DriverAvailabilityNotifier:**
- `toggleAvailability()` - Toggle driver status
- `setAvailability()` - Set explicit availability

## Database Setup

### 1. Run Migration

Execute the SQL migration script in Supabase dashboard:
```bash
# Copy the contents of supabase_migration.sql and run in SQL editor
```

### 2. Enable PostGIS

The migration enables PostGIS extension automatically with:
```sql
CREATE EXTENSION IF NOT EXISTS postgis;
```

### 3. RPC Functions

Two custom RPC functions are created:

**get_nearby_drivers(user_location, radius_meters)**
- Finds available drivers within specified radius
- Returns driver ID, name, availability, location, rating, distance
- Uses ST_DWithin for efficient geographic queries

**update_driver_location(driver_id, latitude, longitude)**
- Updates driver location with timestamp
- Converts lat/lng to PostGIS POINT

## Flutter Setup

### 1. Add Dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  supabase_flutter: ^2.5.0
  flutter_riverpod: ^2.4.0
  riverpod_generator: ^2.3.0
  google_maps_flutter: ^2.5.0

dev_dependencies:
  build_runner: ^2.4.0
  riverpod_generator: ^2.3.0
```

### 2. Initialize Supabase

```dart
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/supabase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize SupabaseService
  final supabaseService = SupabaseService();
  await supabaseService.initialize(
    url: 'YOUR_SUPABASE_URL',
    anonKey: 'YOUR_SUPABASE_ANON_KEY',
  );
  
  runApp(MyApp());
}
```

### 3. Use Providers in Widgets

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/ride_providers.dart';

class RideRequestScreen extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch current ride status
    final currentRide = ref.watch(currentRideProvider);
    
    return currentRide.when(
      data: (ride) {
        if (ride == null) return RequestRideForm();
        return RideTrackingScreen(ride: ride);
      },
      loading: () => LoadingWidget(),
      error: (err, stack) => ErrorWidget(error: err),
    );
  }
}
```

### 4. Request a Ride Example

```dart
final currentRide = ref.read(currentRideProvider.notifier);

await currentRide.requestRide(
  riderId: userId,
  pickupLocation: LatLng(40.7128, -74.0060),
  destinationLocation: LatLng(40.7489, -73.9680),
  pickupAddress: '1 Times Square',
  destinationAddress: '350 Fifth Avenue',
  estimatedFare: 12.50,
);
```

### 5. Track Nearby Drivers

```dart
final userLocation = LatLng(40.7128, -74.0060);
final nearbyDrivers = ref.watch(
  nearbyDriversProvider(_NearbyDriversParams(
    location: userLocation,
    radiusInMeters: 5000,
  ))
);

nearbyDrivers.when(
  data: (drivers) => DriverListView(drivers: drivers),
  loading: () => CircularProgressIndicator(),
  error: (err, stack) => ErrorWidget(error: err),
);
```

### 6. Real-Time Ride Tracking

```dart
// Subscribe to ride status changes
final rideStatus = ref.watch(rideStatusStreamProvider('ride-id-123'));

rideStatus.when(
  data: (ride) {
    if (ride == null) return SizedBox();
    return Text('Status: ${ride.status.value}');
  },
  loading: () => CircularProgressIndicator(),
  error: (err, stack) => ErrorWidget(error: err),
);
```

### 7. Driver Location Updates

```dart
// Listen to driver's real-time location
final driverLocation = ref.watch(
  driverLocationStreamProvider('driver-id-123')
);

driverLocation.when(
  data: (driver) {
    if (driver?.location != null) {
      // Update map marker with new location
      updateMarker(driver!.location!);
    }
  },
  loading: () => SizedBox(),
  error: (err, stack) => SizedBox(),
);
```

## Key Features Implemented

✅ **Location Tracking**: Real-time driver location updates using PostGIS  
✅ **Nearby Drivers**: PostGIS RPC to find drivers within radius  
✅ **Real-Time Streams**: Supabase streams for live updates  
✅ **State Management**: Riverpod for reactive UI  
✅ **Type Safety**: Dart models with strong typing  
✅ **RLS Security**: Row-level security for data privacy  
✅ **Ride Lifecycle**: Complete status tracking  
✅ **Rating System**: Post-ride ratings for both parties  

## Architecture Benefits

- **Separation of Concerns**: Models, Services, and Providers are isolated
- **Singleton Pattern**: Single database connection instance
- **Reactive**: Riverpod providers auto-update when dependencies change
- **Real-Time**: Built-in Supabase streaming for live updates
- **Type-Safe**: Full type annotations throughout
- **Scalable**: Easy to add new features and endpoints

## Next Steps

1. Implement UI widgets for rider/driver screens
2. Add Google Maps integration for map display
3. Implement payment processing
4. Add push notifications for ride acceptance
5. Create driver ratings and reviews system
6. Add chat functionality between rider and driver
7. Implement trip history and analytics

## Error Handling

All service methods throw exceptions with descriptive messages:
```dart
try {
  await supabase.requestRide(...);
} catch (e) {
  print('Error: $e');
}
```

Providers handle errors with AsyncValue.error state for UI handling.

## Performance Tips

- Use `.inFilter()` and `.eq()` for efficient queries
- Index frequently queried columns (already set in migration)
- Limit stream subscriptions to active screens only
- Paginate ride history for better performance
- Cache nearby drivers to reduce API calls

## Security Considerations

- RLS policies enforce data isolation
- Use authenticated Supabase client
- Validate location data before storing
- Rate limiting on API endpoints (configure in Supabase)
- Store sensitive data (payment info) securely

## Support

For issues with:
- **Supabase**: https://supabase.io/docs
- **Flutter Riverpod**: https://riverpod.dev
- **PostGIS**: https://postgis.net/documentation
- **Google Maps Flutter**: https://pub.dev/packages/google_maps_flutter
