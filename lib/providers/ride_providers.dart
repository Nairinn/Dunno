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

// ============ INCOMING RIDES STREAM PROVIDER ============

/// StreamProvider for incoming rides for a specific driver
final incomingRidesProvider =
    StreamProvider.family<List<Ride>, String>((ref, driverId) {
  final supabase = ref.watch(supabaseServiceProvider);
  
  return supabase.client
      .from('rides')
      .stream(primaryKey: ['id'])
      .eq('status', 'searching')
      .order('created_at', ascending: false)
      .map((rides) {
        print('[STREAM] Received ${rides.length} incoming rides');
        return rides
            .map((rideJson) {
              print('[STREAM] Ride: ${rideJson['id']}, status: ${rideJson['status']}');
              return Ride.fromJson(rideJson);
            })
            .toList();
      }).handleError((error) {
        print('[STREAM ERROR] Failed to stream rides: $error');
        return [];
      });
});

/// StreamProvider for fare offers on a specific ride
final fareOffersProvider =
    StreamProvider.family<List<Map<String, dynamic>>, String>((ref, rideId) {
  final supabase = ref.watch(supabaseServiceProvider);
  
  print('[OFFERS] Watching offers for ride: $rideId');
  
  return supabase.client
      .from('fare_offers')
      .stream(primaryKey: ['id'])
      .eq('ride_id', rideId)
      .order('created_at', ascending: false)
      .map((offers) {
        print('[OFFERS] Stream received ${offers.length} offers for ride $rideId');
        offers.forEach((offer) {
          print('[OFFERS] Offer: $offer');
        });
        return List<Map<String, dynamic>>.from(offers);
      })
      .handleError((error) {
        print('[OFFERS] Stream error for ride $rideId: $error');
        return [];
      });
});

// ============ CONVENIENCE PROVIDERS ============

/// Provider to get formatted ride status
final formattedRideStatusProvider =
    Provider.family<String, RideStatus>((ref, status) {
  switch (status) {
    case RideStatus.searching:
      return 'Looking for nearby drivers...';
    case RideStatus.accepted:
      return 'Driver is on the way';
    case RideStatus.driverArrived:
      return 'Driver has arrived!';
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
      ride.status == RideStatus.driverArrived ||
      ride.status == RideStatus.ongoing;
});

// ============ RIDE REQUEST STATE ============

class RideRequestState {
  final Ride? ride;
  final bool isLoading;
  final String? error;
  final List<Ride> incomingRequests;

  RideRequestState({
    this.ride,
    this.isLoading = false,
    this.error,
    this.incomingRequests = const [],
  });

  RideRequestState copyWith({
    Ride? ride,
    bool? isLoading,
    String? error,
    List<Ride>? incomingRequests,
  }) {
    return RideRequestState(
      ride: ride ?? this.ride,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      incomingRequests: incomingRequests ?? this.incomingRequests,
    );
  }
}

class RideRequestNotifier extends StateNotifier<RideRequestState> {
  final SupabaseService supabaseService;

  RideRequestNotifier(this.supabaseService) : super(RideRequestState());

  /// Rider: Request a ride
  Future<void> requestRide({
    required String riderId,
    required LatLng pickupLocation,
    required LatLng destinationLocation,
    required String pickupAddress,
    required String destinationAddress,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      print('[RIDE] Requesting ride from $pickupAddress to $destinationAddress');
      
      final ride = await supabaseService.requestRide(
        riderId: riderId,
        pickupLocation: pickupLocation,
        destinationLocation: destinationLocation,
        pickupAddress: pickupAddress,
        destinationAddress: destinationAddress,
      );

      print('[RIDE] Ride requested: ${ride.id}');
      // IMPORTANT: Store the ride in state so riders can see offers
      state = state.copyWith(isLoading: false, ride: ride);
    } catch (e) {
      print('[RIDE] Error requesting ride: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Driver: Accept incoming ride request
  Future<void> acceptRide({
    required String rideId,
    required String driverId,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      print('[RIDE] Driver $driverId accepting ride $rideId');
      await supabaseService.acceptRide(rideId: rideId, driverId: driverId);
      print('[RIDE] Ride accepted');
      
      // Fetch and store the updated ride
      final ride = await supabaseService.getRideDetails(rideId);
      state = state.copyWith(isLoading: false, ride: ride);
    } catch (e) {
      print('[RIDE] Error accepting ride: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Driver: Decline incoming ride request
  Future<void> declineRide(String rideId) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      print('[RIDE] Declining ride $rideId');
      await supabaseService.cancelRide(rideId);
      print('[RIDE] Ride declined');
      state = state.copyWith(isLoading: false);
    } catch (e) {
      print('[RIDE] Error declining ride: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Update ride status
  Future<void> updateRideStatus(String rideId, RideStatus status) async {
    try {
      await supabaseService.updateRideStatus(rideId: rideId, status: status);
    } catch (e) {
      print('[RIDE] Error updating status: $e');
    }
  }

  /// Driver sends a fare offer
  Future<void> sendFareOffer({
    required String rideId,
    required String driverId,
    required double amount,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      print('[OFFER] Driver $driverId sending offer: \$$amount for ride $rideId');
      await supabaseService.sendFareOffer(
        rideId: rideId,
        driverId: driverId,
        amount: amount,
      );
      print('[OFFER] Fare offer sent');
      state = state.copyWith(isLoading: false);
    } catch (e) {
      print('[OFFER] Error sending offer: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Rider accepts or counter offers
  Future<void> respondToOffer({
    required String offerId,
    required String response, // 'accepted' or 'counter'
    required double? counterAmount,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      print('[OFFER] Rider responding: $response');
      await supabaseService.respondToOffer(
        offerId: offerId,
        response: response,
        counterAmount: counterAmount,
      );
      print('[OFFER] Response recorded');
      state = state.copyWith(isLoading: false);
    } catch (e) {
      print('[OFFER] Error responding to offer: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}

/// Provider for ride request state
final rideRequestProvider = StateNotifierProvider((ref) {
  final supabaseService = ref.watch(supabaseServiceProvider);
  return RideRequestNotifier(supabaseService);
});
