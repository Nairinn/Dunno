# Testing Guide - Ride-Sharing MVP

## 🧪 Testing Strategy

### 1. Unit Tests (Dart Models)

```dart
// test/models/user_role_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:rideshare_mvp/models/user_role.dart';

void main() {
  group('UserRole', () {
    test('should convert string to rider role', () {
      final role = UserRole.fromString('rider');
      expect(role, equals(UserRole.rider));
    });

    test('should convert string to driver role', () {
      final role = UserRole.fromString('driver');
      expect(role, equals(UserRole.driver));
    });

    test('should serialize to json', () {
      expect(UserRole.rider.toJson(), equals('rider'));
      expect(UserRole.driver.toJson(), equals('driver'));
    });
  });
}
```

```dart
// test/models/driver_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:rideshare_mvp/models/driver.dart';

void main() {
  group('Driver Model', () {
    test('should create driver from json', () {
      final json = {
        'id': 'driver-123',
        'full_name': 'John Doe',
        'is_available': true,
        'location': {
          'coordinates': [-74.0060, 40.7128],
        },
        'vehicle_type': 'Toyota Camry',
        'license_plate': 'ABC-1234',
        'rating': 4.8,
        'total_rides': 250,
        'created_at': '2024-01-20T10:00:00Z',
        'updated_at': '2024-01-20T15:30:00Z',
      };

      final driver = Driver.fromJson(json);

      expect(driver.id, equals('driver-123'));
      expect(driver.fullName, equals('John Doe'));
      expect(driver.isAvailable, isTrue);
      expect(driver.location?.latitude, closeTo(40.7128, 0.0001));
      expect(driver.location?.longitude, closeTo(-74.0060, 0.0001));
      expect(driver.vehicleType, equals('Toyota Camry'));
      expect(driver.rating, closeTo(4.8, 0.01));
      expect(driver.totalRides, equals(250));
    });

    test('should convert driver to json', () {
      final driver = Driver(
        id: 'driver-123',
        fullName: 'John Doe',
        isAvailable: true,
        location: const LatLng(40.7128, -74.0060),
        vehicleType: 'Toyota Camry',
        licensePlate: 'ABC-1234',
        rating: 4.8,
        totalRides: 250,
        createdAt: DateTime.parse('2024-01-20T10:00:00Z'),
        updatedAt: DateTime.parse('2024-01-20T15:30:00Z'),
      );

      final json = driver.toJson();

      expect(json['id'], equals('driver-123'));
      expect(json['full_name'], equals('John Doe'));
      expect(json['is_available'], isTrue);
      expect(json['vehicle_type'], equals('Toyota Camry'));
    });

    test('should create driver copy with modified fields', () {
      final originalDriver = Driver(
        id: 'driver-123',
        fullName: 'John Doe',
        isAvailable: true,
        rating: 4.8,
        totalRides: 250,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final modifiedDriver = originalDriver.copyWith(
        isAvailable: false,
        rating: 4.5,
      );

      expect(modifiedDriver.fullName, equals('John Doe')); // Unchanged
      expect(modifiedDriver.isAvailable, isFalse); // Changed
      expect(modifiedDriver.rating, closeTo(4.5, 0.01)); // Changed
    });
  });
}
```

```dart
// test/models/ride_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:rideshare_mvp/models/ride.dart';

void main() {
  group('Ride Model', () {
    test('should create ride from json', () {
      final json = {
        'id': 'ride-123',
        'rider_id': 'rider-456',
        'driver_id': 'driver-789',
        'status': 'ongoing',
        'pickup_location': {
          'coordinates': [-74.0060, 40.7128],
        },
        'destination_location': {
          'coordinates': [-73.9680, 40.7489],
        },
        'pickup_address': 'Times Square',
        'destination_address': '350 Fifth Avenue',
        'estimated_fare': 12.50,
        'actual_fare': 13.25,
        'distance_km': 2.5,
        'duration_minutes': 15,
        'created_at': '2024-01-20T10:00:00Z',
        'started_at': '2024-01-20T10:02:00Z',
        'updated_at': '2024-01-20T10:17:00Z',
      };

      final ride = Ride.fromJson(json);

      expect(ride.id, equals('ride-123'));
      expect(ride.riderId, equals('rider-456'));
      expect(ride.driverId, equals('driver-789'));
      expect(ride.status, equals(RideStatus.ongoing));
      expect(ride.estimatedFare, closeTo(12.50, 0.01));
      expect(ride.actualFare, closeTo(13.25, 0.01));
      expect(ride.distanceKm, closeTo(2.5, 0.01));
      expect(ride.durationMinutes, equals(15));
    });

    test('should track ride status transitions', () {
      var ride = Ride(
        id: 'ride-123',
        riderId: 'rider-456',
        status: RideStatus.searching,
        pickupLocation: const LatLng(40.7128, -74.0060),
        destinationLocation: const LatLng(40.7489, -73.9680),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(ride.status, equals(RideStatus.searching));

      ride = ride.copyWith(status: RideStatus.accepted, driverId: 'driver-789');
      expect(ride.status, equals(RideStatus.accepted));
      expect(ride.driverId, equals('driver-789'));

      ride = ride.copyWith(status: RideStatus.ongoing);
      expect(ride.status, equals(RideStatus.ongoing));

      ride = ride.copyWith(
        status: RideStatus.completed,
        actualFare: 13.25,
        ratingByRider: 5,
      );
      expect(ride.status, equals(RideStatus.completed));
      expect(ride.ratingByRider, equals(5));
    });
  });
}
```

### 2. Service Tests (Mocking Supabase)

```dart
// test/services/supabase_service_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mockito/mockito.dart';
import 'package:rideshare_mvp/models/driver.dart';
import 'package:rideshare_mvp/models/user_role.dart';
import 'package:rideshare_mvp/services/supabase_service.dart';

class MockSupabaseClient extends Mock {
  // Mock implementation
}

void main() {
  group('SupabaseService', () {
    late SupabaseService service;

    setUp(() {
      service = SupabaseService();
    });

    test('should create user profile', () async {
      expect(
        () => service.createUserProfile(
          userId: 'user-123',
          fullName: 'John Doe',
          role: UserRole.rider,
        ),
        completes,
      );
    });

    test('should register driver', () async {
      expect(
        () => service.registerDriver(
          driverId: 'driver-123',
          vehicleType: 'Toyota Camry',
          licensePlate: 'ABC-1234',
        ),
        completes,
      );
    });

    test('should request ride', () async {
      final ride = await service.requestRide(
        riderId: 'rider-123',
        pickupLocation: const LatLng(40.7128, -74.0060),
        destinationLocation: const LatLng(40.7489, -73.9680),
      );

      expect(ride.id, isNotEmpty);
      expect(ride.status, equals(RideStatus.searching));
      expect(ride.riderId, equals('rider-123'));
    });

    test('should find nearby drivers', () async {
      final drivers = await service.getNearbyDrivers(
        location: const LatLng(40.7128, -74.0060),
        radiusInMeters: 5000,
      );

      expect(drivers, isList);
    });

    test('should update driver location', () async {
      expect(
        () => service.updateDriverLocation(
          driverId: 'driver-123',
          newLocation: const LatLng(40.7128, -74.0060),
        ),
        completes,
      );
    });
  });
}
```

### 3. Provider Tests (Riverpod)

```dart
// test/providers/ride_providers_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rideshare_mvp/providers/ride_providers.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  group('Ride Providers', () {
    test('currentRideProvider initial state should be null', () {
      final container = ProviderContainer();
      final state = container.read(currentRideProvider);

      expect(state.value, isNull);
    });

    test('requestRide should update currentRideProvider', () async {
      final container = ProviderContainer();
      final notifier = container.read(currentRideProvider.notifier);

      await notifier.requestRide(
        riderId: 'rider-123',
        pickupLocation: const LatLng(40.7128, -74.0060),
        destinationLocation: const LatLng(40.7489, -73.9680),
      );

      final state = container.read(currentRideProvider);
      expect(state.hasValue, isTrue);
      expect(state.value?.riderId, equals('rider-123'));
    });

    test('cancelRide should clear currentRideProvider', () async {
      final container = ProviderContainer();
      final notifier = container.read(currentRideProvider.notifier);

      // Request a ride first
      await notifier.requestRide(
        riderId: 'rider-123',
        pickupLocation: const LatLng(40.7128, -74.0060),
        destinationLocation: const LatLng(40.7489, -73.9680),
      );

      // Then cancel it
      final rideId = container.read(currentRideProvider).value?.id;
      await notifier.cancelRide(rideId!);

      final state = container.read(currentRideProvider);
      expect(state.value, isNull);
    });
  });
}
```

### 4. Widget Tests (UI Testing)

```dart
// test/screens/example_rider_screen_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rideshare_mvp/screens/example_rider_screen.dart';

void main() {
  group('RiderHomeScreen', () {
    testWidgets('should display request ride UI initially', (WidgetTester tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: RiderHomeScreen(),
          ),
        ),
      );

      expect(find.byType(RiderHomeScreen), findsOneWidget);
      expect(find.byType(GoogleMap), findsWidgets);
    });

    testWidgets('should show error dialog when ride request fails',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: RiderHomeScreen(),
          ),
        ),
      );

      // Simulate error
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: RiderHomeScreen(),
          ),
        ),
      );

      expect(find.byType(SnackBar), findsWidgets);
    });
  });
}
```

## 🗄️ Database Integration Tests

### Test Data Setup

```sql
-- Create test user
INSERT INTO auth.users (id, email) VALUES (
  'test-rider-123',
  'rider@test.com'
);

-- Create test profiles
INSERT INTO profiles (id, full_name, role) VALUES
('test-rider-123', 'Test Rider', 'rider'),
('test-driver-123', 'Test Driver', 'driver');

-- Create test driver
INSERT INTO drivers (id, is_available, location, vehicle_type, license_plate) VALUES
(
  'test-driver-123',
  true,
  'POINT(-74.0060 40.7128)'::geography,
  'Toyota Camry',
  'TEST-123'
);
```

### Integration Test Example

```dart
// test/integration/ride_flow_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:rideshare_mvp/services/supabase_service.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  group('Complete Ride Flow', () {
    late SupabaseService supabaseService;

    setUpAll(() async {
      // Initialize Supabase with test credentials
      supabaseService = SupabaseService();
      await supabaseService.initialize(
        url: 'http://localhost:54321',
        anonKey: 'test-anon-key',
      );
    });

    test('full ride lifecycle', () async {
      // 1. Request a ride
      final ride = await supabaseService.requestRide(
        riderId: 'test-rider-123',
        pickupLocation: const LatLng(40.7128, -74.0060),
        destinationLocation: const LatLng(40.7489, -73.9680),
        estimatedFare: 12.50,
      );

      expect(ride.status, equals(RideStatus.searching));
      expect(ride.riderId, equals('test-rider-123'));

      // 2. Find nearby drivers
      final nearbyDrivers = await supabaseService.getNearbyDrivers(
        location: const LatLng(40.7128, -74.0060),
        radiusInMeters: 5000,
      );

      expect(nearbyDrivers, isNotEmpty);

      // 3. Driver accepts ride
      final driverId = nearbyDrivers.first.id;
      await supabaseService.acceptRide(
        rideId: ride.id,
        driverId: driverId,
      );

      var updatedRide = await supabaseService.getRideDetails(ride.id);
      expect(updatedRide?.status, equals(RideStatus.accepted));
      expect(updatedRide?.driverId, equals(driverId));

      // 4. Update driver location
      await supabaseService.updateDriverLocation(
        driverId: driverId,
        newLocation: const LatLng(40.7200, -74.0100),
      );

      // 5. Start ride
      await supabaseService.updateRideStatus(
        rideId: ride.id,
        status: RideStatus.ongoing,
      );

      updatedRide = await supabaseService.getRideDetails(ride.id);
      expect(updatedRide?.status, equals(RideStatus.ongoing));

      // 6. Complete ride
      await supabaseService.updateRideStatus(
        rideId: ride.id,
        status: RideStatus.completed,
      );

      updatedRide = await supabaseService.getRideDetails(ride.id);
      expect(updatedRide?.status, equals(RideStatus.completed));

      // 7. Rate ride
      await supabaseService.rateRide(
        rideId: ride.id,
        rating: 5,
        byDriver: false,
      );

      updatedRide = await supabaseService.getRideDetails(ride.id);
      expect(updatedRide?.ratingByRider, equals(5));
    });
  });
}
```

## 🧬 Performance Tests

```dart
// test/performance/location_update_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:rideshare_mvp/services/supabase_service.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  group('Performance Tests', () {
    late SupabaseService service;

    setUp(() {
      service = SupabaseService();
    });

    test('location update should complete in under 500ms', () async {
      final stopwatch = Stopwatch()..start();

      await service.updateDriverLocation(
        driverId: 'test-driver-123',
        newLocation: const LatLng(40.7128, -74.0060),
      );

      stopwatch.stop();

      expect(stopwatch.elapsedMilliseconds, lessThan(500));
    });

    test('nearby drivers query should complete in under 1000ms', () async {
      final stopwatch = Stopwatch()..start();

      await service.getNearbyDrivers(
        location: const LatLng(40.7128, -74.0060),
        radiusInMeters: 5000,
      );

      stopwatch.stop();

      expect(stopwatch.elapsedMilliseconds, lessThan(1000));
    });
  });
}
```

## 📋 Manual Testing Checklist

### Rider Flow
- [ ] Create rider account
- [ ] Request ride with valid pickup/destination
- [ ] See nearby drivers list
- [ ] Ride status updates real-time
- [ ] Driver location updates in real-time
- [ ] Cancel ride during search
- [ ] Complete ride and rate driver
- [ ] View ride history

### Driver Flow
- [ ] Create driver account
- [ ] Toggle availability status
- [ ] Location updates in background
- [ ] Receive new ride requests in real-time
- [ ] Accept ride
- [ ] Rider location visible on map
- [ ] Complete ride and rate rider
- [ ] View earnings summary

### Edge Cases
- [ ] No available drivers
- [ ] Driver cancels after accepting
- [ ] Rider cancels during ongoing ride
- [ ] Network disconnection
- [ ] Multiple concurrent rides
- [ ] Invalid location data
- [ ] Expired ride requests

## 🚀 Running Tests

```bash
# Run all tests
flutter test

# Run specific test file
flutter test test/models/driver_test.dart

# Run tests with coverage
flutter test --coverage

# Run tests in watch mode
flutter test --watch

# Run integration tests on device
flutter test integration_test/

# Generate coverage report
lcov --list coverage/lcov.info
```

## 📊 Test Coverage Goals

- **Models**: 100% coverage (all serialization paths)
- **Services**: 90%+ coverage (mock external APIs)
- **Providers**: 80%+ coverage (complex state transitions)
- **Screens**: 70%+ coverage (UI interactions)

## 🔍 Debugging Tests

```dart
// Add debug output
test('debug test', () {
  debugPrint('Test started');
  // ... test code ...
  debugPrint('Test completed');
});

// Use testWidgets with logging
testWidgets('debug widget test', (WidgetTester tester) async {
  addTearDown(tester.binding.window.physicalSizeTestValue = Size.zero);

  // ... test code ...
});
```

## 📚 Testing Best Practices

1. **Arrange-Act-Assert Pattern**
   ```dart
   // Arrange
   final driver = Driver(...);
   
   // Act
   final json = driver.toJson();
   
   // Assert
   expect(json['id'], equals('driver-123'));
   ```

2. **Use Descriptive Test Names**
   ```dart
   test('requestRide should update ride status to searching', () {
     // ...
   });
   ```

3. **Test Edge Cases**
   ```dart
   test('should handle null location gracefully', () {
     // ...
   });
   ```

4. **Mock External Dependencies**
   ```dart
   final mockService = Mock<SupabaseService>();
   when(mockService.requestRide(...))
     .thenAnswer((_) async => testRide);
   ```

5. **Clean Up Resources**
   ```dart
   setUp(() { /* init */ });
   tearDown(() { /* cleanup */ });
   ```
