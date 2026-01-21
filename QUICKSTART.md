# Quick Start Guide - Ride-Sharing MVP

## 🚀 Getting Started in 5 Minutes

### Step 1: Supabase Setup

1. Create a new Supabase project: https://supabase.com
2. Go to SQL Editor and create a new query
3. Copy-paste the entire contents of `supabase_migration.sql`
4. Run the query (this creates all tables, indexes, RLS policies, and RPC functions)
5. Copy your Supabase URL and Anon Key from Settings → API

### Step 2: Flutter Project Setup

```bash
# Clone/navigate to your project
cd your-rideshare-project

# Get dependencies
flutter pub get

# (Optional) Generate Riverpod providers if using annotations
flutter pub run build_runner build
```

### Step 3: Environment Configuration

Create `.env` file in your project root:
```
SUPABASE_URL=https://xxxxx.supabase.co
SUPABASE_ANON_KEY=eyJxxxxx
```

Or add directly to main.dart:
```dart
const String SUPABASE_URL = 'YOUR_PROJECT_URL';
const String SUPABASE_ANON_KEY = 'YOUR_ANON_KEY';
```

### Step 4: Initialize in main.dart

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'services/supabase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Supabase
  final supabaseService = SupabaseService();
  await supabaseService.initialize(
    url: 'YOUR_SUPABASE_URL',
    anonKey: 'YOUR_SUPABASE_ANON_KEY',
  );
  
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ride-Share MVP',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
```

## 📱 Core Usage Examples

### Example 1: Create User Profile (After Auth)

```dart
import 'services/supabase_service.dart';
import 'models/user_role.dart';

final supabase = SupabaseService();

await supabase.createUserProfile(
  userId: 'user-uuid-from-auth',
  fullName: 'John Doe',
  role: UserRole.rider,
);
```

### Example 2: Register as Driver

```dart
await supabase.registerDriver(
  driverId: 'driver-uuid',
  vehicleType: 'Toyota Camry',
  licensePlate: 'ABC-1234',
);

// Update availability
await supabase.updateDriverAvailability(
  driverId: 'driver-uuid',
  isAvailable: true,
);
```

### Example 3: Request a Ride (Rider)

```dart
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'providers/ride_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RequestRideWidget extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentRide = ref.read(currentRideProvider.notifier);
    
    return ElevatedButton(
      onPressed: () async {
        try {
          await currentRide.requestRide(
            riderId: userId,
            pickupLocation: LatLng(40.7128, -74.0060),
            destinationLocation: LatLng(40.7489, -73.9680),
            pickupAddress: 'Times Square',
            destinationAddress: '350 Fifth Avenue',
            estimatedFare: 12.50,
          );
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      },
      child: const Text('Request Ride'),
    );
  }
}
```

### Example 4: Find Nearby Drivers

```dart
class NearbyDriversWidget extends ConsumerWidget {
  final LatLng userLocation;

  const NearbyDriversWidget({required this.userLocation});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nearbyDrivers = ref.watch(
      nearbyDriversProvider(
        _NearbyDriversParams(
          location: userLocation,
          radiusInMeters: 5000, // 5km radius
        ),
      ),
    );

    return nearbyDrivers.when(
      data: (drivers) => ListView.builder(
        itemCount: drivers.length,
        itemBuilder: (context, index) {
          final driver = drivers[index];
          return ListTile(
            title: Text(driver.fullName),
            subtitle: Text(
              'Rating: ${driver.rating.toStringAsFixed(1)} ⭐',
            ),
            trailing: Text(
              '${(driver.location != null ? 'Distance: ${(driver.location!.latitude - userLocation.latitude).abs() * 111}km' : 'N/A')}',
            ),
          );
        },
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(
        child: Text('Error: $error'),
      ),
    );
  }
}
```

### Example 5: Track Ride Status in Real-Time

```dart
class RideTrackingWidget extends ConsumerWidget {
  final String rideId;

  const RideTrackingWidget({required this.rideId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rideStatus = ref.watch(rideStatusStreamProvider(rideId));

    return rideStatus.when(
      data: (ride) {
        if (ride == null) {
          return const Text('Ride not found');
        }
        
        return Column(
          children: [
            Text('Status: ${ride.status.value}'),
            Text('Driver: ${ride.driverId ?? "Searching..."}'),
            if (ride.driverId != null)
              DriverLocationMarker(driverId: ride.driverId!),
          ],
        );
      },
      loading: () => const CircularProgressIndicator(),
      error: (error, stack) => Text('Error: $error'),
    );
  }
}

class DriverLocationMarker extends ConsumerWidget {
  final String driverId;

  const DriverLocationMarker({required this.driverId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driverLocation = ref.watch(driverLocationStreamProvider(driverId));

    return driverLocation.when(
      data: (driver) {
        if (driver?.location == null) {
          return const Text('Loading driver location...');
        }
        
        return Text(
          'Driver at: ${driver!.location!.latitude}, ${driver.location!.longitude}',
        );
      },
      loading: () => const SizedBox(),
      error: (error, stack) => const SizedBox(),
    );
  }
}
```

### Example 6: Update Driver Location (Every 5 seconds)

```dart
import 'dart:async';

class DriverLocationService {
  final SupabaseService supabase;
  final String driverId;
  Timer? _locationTimer;

  DriverLocationService({required this.supabase, required this.driverId});

  void startLocationTracking(LocationStream locationStream) {
    // Update every 5 seconds
    _locationTimer = Timer.periodic(Duration(seconds: 5), (_) async {
      final position = await Geolocator.getCurrentPosition();
      
      try {
        await supabase.updateDriverLocation(
          driverId: driverId,
          newLocation: LatLng(position.latitude, position.longitude),
        );
      } catch (e) {
        print('Error updating location: $e');
      }
    });
  }

  void stopLocationTracking() {
    _locationTimer?.cancel();
  }
}
```

### Example 7: Accept a Ride (Driver)

```dart
class RideAcceptButton extends ConsumerWidget {
  final String rideId;
  final String driverId;

  const RideAcceptButton({
    required this.rideId,
    required this.driverId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ElevatedButton.icon(
      onPressed: () async {
        final currentRide = ref.read(currentRideProvider.notifier);
        
        try {
          await currentRide.acceptRide(
            rideId: rideId,
            driverId: driverId,
          );
          
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ride accepted!')),
          );
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      },
      icon: const Icon(Icons.check),
      label: const Text('Accept Ride'),
    );
  }
}
```

### Example 8: Rate a Ride

```dart
Future<void> rateRide({
  required String rideId,
  required int rating,
  required bool byDriver,
}) async {
  final currentRide = ref.read(currentRideProvider.notifier);
  
  try {
    await currentRide.rateRide(
      rideId: rideId,
      rating: rating,
      byDriver: byDriver,
    );
  } catch (e) {
    print('Error rating ride: $e');
  }
}
```

## 🔧 Troubleshooting

### Issue: "Extension postgis does not exist"
**Solution**: You need to enable PostGIS in your Supabase database extensions panel.

### Issue: "RPC function not found"
**Solution**: Make sure you ran the complete migration SQL script.

### Issue: "Connection refused to Supabase"
**Solution**: Check your URL and Anon Key are correct in main.dart

### Issue: "RLS policy violation"
**Solution**: Ensure your auth user is properly authenticated before database operations.

## 📊 Database Queries Reference

```sql
-- Check all tables created
SELECT * FROM information_schema.tables WHERE table_schema = 'public';

-- Check RPC functions
SELECT * FROM pg_proc WHERE proname LIKE 'get_%' OR proname LIKE 'update_%';

-- Check nearby drivers (manual test)
SELECT * FROM get_nearby_drivers(
  'POINT(-74.0060 40.7128)'::geography,
  5000
);

-- Get all available drivers
SELECT d.id, p.full_name, d.location FROM drivers d
JOIN profiles p ON d.id = p.id
WHERE d.is_available = true;
```

## 🎯 Next Steps

1. ✅ Set up Supabase
2. ✅ Initialize Flutter project
3. ✅ Implement authentication (Firebase/Supabase Auth)
4. ✅ Build rider request UI
5. ✅ Build driver acceptance UI
6. ✅ Add Google Maps for location display
7. ✅ Implement payment processing
8. ✅ Add push notifications

## 📚 Resources

- [Supabase Documentation](https://supabase.io/docs)
- [Flutter Riverpod Guide](https://riverpod.dev)
- [PostGIS Documentation](https://postgis.net/documentation)
- [Google Maps Flutter](https://pub.dev/packages/google_maps_flutter)
- [Supabase Flutter Package](https://pub.dev/packages/supabase_flutter)
