import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/driver.dart';
import '../models/ride.dart';
import '../models/user_role.dart';
import '../services/supabase_service.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

// ============ SINGLETON PROVIDERS ============

/// Provider for SupabaseService singleton
final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  return SupabaseService();
});

/// Provider for current authenticated user
final currentUserProvider = StateProvider<User?>((ref) {
  final supabase = ref.watch(supabaseServiceProvider);
  return supabase.currentUser;
});

// ============ PROFILE PROVIDERS ============

/// FutureProvider for user profile data
final userProfileProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((ref, userId) async {
  final supabase = ref.watch(supabaseServiceProvider);
  return await supabase.getUserProfile(userId);
});

/// FutureProvider for user role
final userRoleProvider =
    FutureProvider.family<UserRole?, String>((ref, userId) async {
  final profile = await ref.watch(userProfileProvider(userId).future);
  if (profile != null) {
    return UserRole.fromString(profile['role'] as String);
  }
  return null;
});

// ============ DRIVER PROVIDERS ============

/// FutureProvider for driver profile
final driverProfileProvider =
    FutureProvider.family<Driver?, String>((ref, driverId) async {
  final supabase = ref.watch(supabaseServiceProvider);
  return await supabase.getDriverProfile(driverId);
});

/// FutureProvider for nearby drivers
final nearbyDriversProvider =
    FutureProvider.family<List<Driver>, _NearbyDriversParams>(
        (ref, params) async {
  final supabase = ref.watch(supabaseServiceProvider);
  return await supabase.getNearbyDrivers(
    location: params.location,
    radiusInMeters: params.radiusInMeters,
  );
});

/// FutureProvider for all available drivers
final availableDriversProvider = FutureProvider<List<Driver>>((ref) async {
  final supabase = ref.watch(supabaseServiceProvider);
  return await supabase.getAvailableDrivers();
});

/// StateNotifierProvider for driver availability toggle
final driverAvailabilityProvider =
    StateNotifierProvider<DriverAvailabilityNotifier, bool>((ref) {
  final supabase = ref.watch(supabaseServiceProvider);
  return DriverAvailabilityNotifier(supabase);
});

// ============ RIDE PROVIDERS ============

/// StateNotifierProvider to track current ride status in real-time
final currentRideProvider =
    StateNotifierProvider<CurrentRideNotifier, AsyncValue<Ride?>>(
  (ref) {
    final supabase = ref.watch(supabaseServiceProvider);
    return CurrentRideNotifier(supabase);
  },
);

/// StreamProvider for real-time ride status updates
final rideStatusStreamProvider =
    StreamProvider.family<Ride?, String>((ref, rideId) {
  final supabase = ref.watch(supabaseServiceProvider);
  return supabase.streamRideStatus(rideId);
});

/// StreamProvider for driver location updates
final driverLocationStreamProvider =
    StreamProvider.family<Driver?, String>((ref, driverId) {
  final supabase = ref.watch(supabaseServiceProvider);
  return supabase.streamDriverLocation(driverId);
});

/// StreamProvider for active rides (driver perspective)
final driverRidesStreamProvider =
    StreamProvider.family<List<Ride>, String>((ref, driverId) {
  final supabase = ref.watch(supabaseServiceProvider);
  return supabase.streamDriverRides(driverId);
});

/// StreamProvider for active rides (rider perspective)
final riderRidesStreamProvider =
    StreamProvider.family<List<Ride>, String>((ref, riderId) {
  final supabase = ref.watch(supabaseServiceProvider);
  return supabase.streamRiderRides(riderId);
});

/// FutureProvider for ride history
final rideHistoryProvider =
    FutureProvider.family<List<Ride>, String>((ref, userId) async {
  final supabase = ref.watch(supabaseServiceProvider);
  return await supabase.getRideHistory(userId);
});

// ============ STATE NOTIFIERS ============

/// Parameters for nearby drivers query
class _NearbyDriversParams {
  final LatLng location;
  final double radiusInMeters;

  _NearbyDriversParams({
    required this.location,
    this.radiusInMeters = 5000,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _NearbyDriversParams &&
          runtimeType == other.runtimeType &&
          location == other.location &&
          radiusInMeters == other.radiusInMeters;

  @override
  int get hashCode => location.hashCode ^ radiusInMeters.hashCode;
}

/// StateNotifier for managing driver availability
class DriverAvailabilityNotifier extends StateNotifier<bool> {
  final SupabaseService _supabaseService;

  DriverAvailabilityNotifier(this._supabaseService) : super(false);

  /// Toggle driver availability
  Future<void> toggleAvailability(String driverId) async {
    try {
      final newState = !state;
      await _supabaseService.updateDriverAvailability(
        driverId: driverId,
        isAvailable: newState,
      );
      state = newState;
    } catch (e) {
      rethrow;
    }
  }

  /// Set availability explicitly
  Future<void> setAvailability(String driverId, bool isAvailable) async {
    try {
      await _supabaseService.updateDriverAvailability(
        driverId: driverId,
        isAvailable: isAvailable,
      );
      state = isAvailable;
    } catch (e) {
      rethrow;
    }
  }
}

/// StateNotifier for current ride tracking
class CurrentRideNotifier extends StateNotifier<AsyncValue<Ride?>> {
  final SupabaseService _supabaseService;

  CurrentRideNotifier(this._supabaseService) : super(const AsyncValue.data(null));

  /// Request a new ride
  Future<void> requestRide({
    required String riderId,
    required LatLng pickupLocation,
    required LatLng destinationLocation,
    String? pickupAddress,
    String? destinationAddress,
    double? estimatedFare,
  }) async {
    state = const AsyncValue.loading();
    try {
      final ride = await _supabaseService.requestRide(
        riderId: riderId,
        pickupLocation: pickupLocation,
        destinationLocation: destinationLocation,
        pickupAddress: pickupAddress,
        destinationAddress: destinationAddress,
        estimatedFare: estimatedFare,
      );
      state = AsyncValue.data(ride);

      // Start listening to ride updates
      _listenToRideUpdates(ride.id);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  /// Accept a ride (driver)
  Future<void> acceptRide({
    required String rideId,
    required String driverId,
  }) async {
    try {
      await _supabaseService.acceptRide(
        rideId: rideId,
        driverId: driverId,
      );
      // Ride updates will be streamed in real-time
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  /// Update ride status
  Future<void> updateRideStatus({
    required String rideId,
    required RideStatus status,
  }) async {
    try {
      await _supabaseService.updateRideStatus(
        rideId: rideId,
        status: status,
      );
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  /// Cancel current ride
  Future<void> cancelRide(String rideId) async {
    try {
      await _supabaseService.cancelRide(rideId);
      state = const AsyncValue.data(null);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  /// Rate the completed ride
  Future<void> rateRide({
    required String rideId,
    required int rating,
    required bool byDriver,
  }) async {
    try {
      await _supabaseService.rateRide(
        rideId: rideId,
        rating: rating,
        byDriver: byDriver,
      );
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  /// Listen to real-time updates for a specific ride
  void _listenToRideUpdates(String rideId) {
    _supabaseService.streamRideStatus(rideId).listen((updatedRide) {
      if (updatedRide != null) {
        state = AsyncValue.data(updatedRide);
      }
    }, onError: (error) {
      state = AsyncValue.error(error, StackTrace.current);
    });
  }

  /// Clear current ride
  void clearRide() {
    state = const AsyncValue.data(null);
  }
}

// ============ CONVENIENCE PROVIDERS ============

/// Provider to get formatted ride status
final formattedRideStatusProvider =
    Provider.family<String, RideStatus>((ref, status) {
  switch (status) {
    case RideStatus.searching:
      return 'Looking for nearby drivers...';
    case RideStatus.accepted:
      return 'Driver accepted your ride';
    case RideStatus.ongoing:
      return 'Ride in progress';
    case RideStatus.completed:
      return 'Ride completed';
    case RideStatus.cancelled:
      return 'Ride cancelled';
  }
});

/// Provider to check if ride is active
final isRideActiveProvider = Provider.family<bool, Ride?>((ref, ride) {
  if (ride == null) return false;
  return ride.status == RideStatus.searching ||
      ride.status == RideStatus.accepted ||
      ride.status == RideStatus.ongoing;
});
