import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/driver.dart';
import '../models/ride.dart';
import '../models/user_role.dart';

/// Service class for all Supabase database operations
class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  late final SupabaseClient _supabaseClient;

  SupabaseService._internal();

  /// Get singleton instance
  factory SupabaseService() {
    return _instance;
  }

  /// Initialize Supabase client
  Future<void> initialize({
    required String url,
    required String anonKey,
  }) async {
    await Supabase.initialize(
      url: url,
      anonKey: anonKey,
    );
    _supabaseClient = Supabase.instance.client;
  }

  /// Get Supabase client instance
  SupabaseClient get client => _supabaseClient;

  /// Get current authenticated user
  User? get currentUser => _supabaseClient.auth.currentUser;

  // ============ PROFILE OPERATIONS ============

  /// Create or update user profile
  Future<void> createUserProfile({
    required String userId,
    required String fullName,
    required UserRole role,
  }) async {
    try {
      await _supabaseClient.from('profiles').upsert({
        'id': userId,
        'full_name': fullName,
        'role': role.toJson(),
      });
    } catch (e) {
      throw Exception('Failed to create profile: $e');
    }
  }

  /// Get user profile by ID
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    try {
      final response = await _supabaseClient
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      return response;
    } catch (e) {
      throw Exception('Failed to fetch profile: $e');
    }
  }

  /// Update user profile
  Future<void> updateUserProfile({
    required String userId,
    required String fullName,
  }) async {
    try {
      await _supabaseClient
          .from('profiles')
          .update({
            'full_name': fullName,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', userId);
    } catch (e) {
      throw Exception('Failed to update profile: $e');
    }
  }

  // ============ DRIVER OPERATIONS ============

  /// Register user as driver
  Future<void> registerDriver({
    required String driverId,
    required String vehicleType,
    required String licensePlate,
  }) async {
    try {
      await _supabaseClient.from('drivers').insert({
        'id': driverId,
        'vehicle_type': vehicleType,
        'license_plate': licensePlate,
        'is_available': false,
        'rating': 5.0,
        'total_rides': 0,
      });
    } catch (e) {
      throw Exception('Failed to register driver: $e');
    }
  }

  /// Get driver profile
  Future<Driver?> getDriverProfile(String driverId) async {
    try {
      final response = await _supabaseClient
          .from('drivers')
          .select('*, profiles(full_name, phone)')
          .eq('id', driverId)
          .maybeSingle();

      if (response != null) {
        return Driver.fromJson(response);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to fetch driver profile: $e');
    }
  }

  /// Update driver availability status
  Future<void> updateDriverAvailability({
    required String driverId,
    required bool isAvailable,
  }) async {
    try {
      await _supabaseClient
          .from('drivers')
          .update({
            'is_available': isAvailable,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', driverId);
    } catch (e) {
      throw Exception('Failed to update driver availability: $e');
    }
  }

  /// Update driver location using the SQL function
  Future<void> updateDriverLocation({
    required String driverId,
    required LatLng newLocation,
  }) async {
    try {
      await _supabaseClient.rpc(
        'update_driver_location',
        params: {
          'driver_id': driverId,
          'latitude': newLocation.latitude,
          'longitude': newLocation.longitude,
        },
      );
    } catch (e) {
      throw Exception('Failed to update driver location: $e');
    }
  }

  /// Get nearby drivers using PostGIS RPC
  Future<List<Driver>> getNearbyDrivers({
    required LatLng location,
    double radiusInMeters = 5000,
  }) async {
    try {
      final response = await _supabaseClient.rpc(
        'get_nearby_drivers',
        params: {
          'user_location':
              'POINT(${location.longitude} ${location.latitude})',
          'radius_meters': radiusInMeters,
        },
      );

      if (response is List) {
        return response
            .map((driver) => Driver.fromJson(driver as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      throw Exception('Failed to fetch nearby drivers: $e');
    }
  }

  /// Get all available drivers
  Future<List<Driver>> getAvailableDrivers() async {
    try {
      final response = await _supabaseClient
          .from('drivers')
          .select('*, profiles(full_name)')
          .eq('is_available', true)
          .order('updated_at', ascending: false);

      return (response as List)
          .map((driver) => Driver.fromJson(driver as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch available drivers: $e');
    }
  }

  // ============ RIDE OPERATIONS ============

  /// Request a new ride
  Future<Ride> requestRide({
    required String riderId,
    required LatLng pickupLocation,
    required LatLng destinationLocation,
    String? pickupAddress,
    String? destinationAddress,
    double? estimatedFare,
  }) async {
    try {
      final response = await _supabaseClient.from('rides').insert({
        'rider_id': riderId,
        'pickup_location':
            'POINT(${pickupLocation.longitude} ${pickupLocation.latitude})',
        'destination_location':
            'POINT(${destinationLocation.longitude} ${destinationLocation.latitude})',
        'pickup_address': pickupAddress,
        'destination_address': destinationAddress,
        'estimated_fare': estimatedFare,
        'status': 'searching',
      }).select().single();

      return Ride.fromJson(response);
    } catch (e) {
      throw Exception('Failed to request ride: $e');
    }
  }

  /// Get ride details
  Future<Ride?> getRideDetails(String rideId) async {
    try {
      final response = await _supabaseClient
          .from('rides')
          .select()
          .eq('id', rideId)
          .maybeSingle();

      if (response != null) {
        return Ride.fromJson(response);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to fetch ride details: $e');
    }
  }

  /// Accept a ride (driver)
  Future<void> acceptRide({
    required String rideId,
    required String driverId,
  }) async {
    try {
      await _supabaseClient
          .from('rides')
          .update({
            'driver_id': driverId,
            'status': 'accepted',
            'driver_accepted_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', rideId);
    } catch (e) {
      throw Exception('Failed to accept ride: $e');
    }
  }

  /// Driver sends fare offer
  Future<String> sendFareOffer({
    required String rideId,
    required String driverId,
    required double amount,
  }) async {
    try {
      final response = await _supabaseClient
          .from('fare_offers')
          .insert({
            'ride_id': rideId,
            'offered_by': 'driver',
            'driver_id': driverId,
            'amount': amount,
            'status': 'pending',
            'created_at': DateTime.now().toIso8601String(),
          })
          .select('id')
          .single();
      return response['id'];
    } catch (e) {
      throw Exception('Failed to send fare offer: $e');
    }
  }

  /// Rider counter offers or accepts
  Future<void> respondToOffer({
    required String offerId,
    required String response, // 'accepted' or 'counter'
    required double? counterAmount,
  }) async {
    try {
      if (response == 'accepted') {
        await _supabaseClient
            .from('fare_offers')
            .update({
              'status': 'accepted',
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', offerId);
      } else if (response == 'counter' && counterAmount != null) {
        await _supabaseClient
            .from('fare_offers')
            .insert({
              'ride_id': (await _supabaseClient
                      .from('fare_offers')
                      .select('ride_id')
                      .eq('id', offerId)
                      .single())['ride_id'],
              'offered_by': 'rider',
              'amount': counterAmount,
              'status': 'pending',
              'created_at': DateTime.now().toIso8601String(),
            });
      }
    } catch (e) {
      throw Exception('Failed to respond to offer: $e');
    }
  }

  /// Get fare offers for a ride
  Future<List<Map<String, dynamic>>> getFareOffers(String rideId) async {
    try {
      return await _supabaseClient
          .from('fare_offers')
          .select()
          .eq('ride_id', rideId)
          .order('created_at', ascending: false);
    } catch (e) {
      throw Exception('Failed to fetch fare offers: $e');
    }
  }

  /// Update ride status
  Future<void> updateRideStatus({
    required String rideId,
    required RideStatus status,
  }) async {
    try {
      final updates = {
        'status': status.toJson(),
        'updated_at': DateTime.now().toIso8601String(),
      };

      // Add timestamps based on status
      if (status == RideStatus.ongoing) {
        updates['started_at'] = DateTime.now().toIso8601String();
      } else if (status == RideStatus.completed) {
        updates['completed_at'] = DateTime.now().toIso8601String();
      }
      // driver_arrived has no extra timestamp needed beyond updated_at

      await _supabaseClient.from('rides').update(updates).eq('id', rideId);
    } catch (e) {
      throw Exception('Failed to update ride status: $e');
    }
  }

  /// Cancel a ride
  Future<void> cancelRide(String rideId) async {
    try {
      await _supabaseClient
          .from('rides')
          .update({
            'status': 'cancelled',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', rideId);
    } catch (e) {
      throw Exception('Failed to cancel ride: $e');
    }
  }

  /// Get user's ride history
  Future<List<Ride>> getRideHistory(String userId) async {
    try {
      final response = await _supabaseClient
          .from('rides')
          .select()
          .or('rider_id.eq.$userId,driver_id.eq.$userId')
          .order('created_at', ascending: false);

      return (response as List)
          .map((ride) => Ride.fromJson(ride as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch ride history: $e');
    }
  }

  /// Rate a ride
  Future<void> rateRide({
    required String rideId,
    required int rating,
    required bool byDriver,
  }) async {
    try {
      final field = byDriver ? 'rating_by_driver' : 'rating_by_rider';
      await _supabaseClient
          .from('rides')
          .update({
            field: rating,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', rideId);
    } catch (e) {
      throw Exception('Failed to rate ride: $e');
    }
  }

  // ============ REAL-TIME STREAMS ============

  /// Stream ride status updates in real-time
  Stream<Ride?> streamRideStatus(String rideId) {
    return _supabaseClient
        .from('rides')
        .stream(primaryKey: ['id'])
        .eq('id', rideId)
        .map((rows) {
          if (rows.isNotEmpty) {
            return Ride.fromJson(rows.first);
          }
          return null;
        });
  }

  /// Stream driver location updates in real-time (includes profiles join fallback)
  Stream<Driver?> streamDriverLocation(String driverId) {
    return _supabaseClient
        .from('drivers')
        .stream(primaryKey: ['id'])
        .eq('id', driverId)
        .asyncMap((rows) async {
          if (rows.isEmpty) return null;
          final driverRow = Map<String, dynamic>.from(rows.first);
          // Enrich with profile data if full_name is missing
          if ((driverRow['full_name'] as String?)?.isEmpty ?? true) {
            try {
              final profile = await _supabaseClient
                  .from('profiles')
                  .select('full_name, phone')
                  .eq('id', driverId)
                  .maybeSingle();
              if (profile != null) {
                driverRow['profiles'] = profile;
              }
            } catch (_) {}
          }
          return Driver.fromJson(driverRow);
        });
  }

  /// Stream active rides for a driver
  Stream<List<Ride>> streamDriverRides(String driverId) {
    return _supabaseClient
        .from('rides')
        .stream(primaryKey: ['id'])
        .eq('driver_id', driverId)
        .map((rows) {
          return rows
              .where((ride) {
                final status = ride['status'] as String?;
                return ['searching', 'accepted', 'driver_arrived', 'ongoing']
                    .contains(status);
              })
              .map((ride) => Ride.fromJson(ride))
              .toList();
        });
  }

  /// Stream active rides for a rider
  Stream<List<Ride>> streamRiderRides(String riderId) {
    return _supabaseClient
        .from('rides')
        .stream(primaryKey: ['id'])
        .eq('rider_id', riderId)
        .map((rows) {
          return rows
              .where((ride) {
                final status = ride['status'] as String?;
                return ['searching', 'accepted', 'driver_arrived', 'ongoing']
                    .contains(status);
              })
              .map((ride) => Ride.fromJson(ride))
              .toList();
        });
  }
}
