import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Enum for ride status lifecycle
enum RideStatus {
  searching('searching'),
  accepted('accepted'),
  driverArrived('driver_arrived'),
  ongoing('ongoing'),
  completed('completed'),
  cancelled('cancelled');

  final String value;

  const RideStatus(this.value);

  /// Convert string to RideStatus enum
  factory RideStatus.fromString(String value) {
    return RideStatus.values.firstWhere(
      (status) => status.value == value.toLowerCase(),
      orElse: () => RideStatus.searching,
    );
  }

  /// Convert RideStatus enum to string
  String toJson() => value;
}

/// Model representing a ride request in the app
class Ride {
  final String id;
  final String riderId;
  final String? driverId;
  final RideStatus status;
  final LatLng pickupLocation;
  final LatLng destinationLocation;
  final String? pickupAddress;
  final String? destinationAddress;
  final double? estimatedFare;
  final double? actualFare;
  final double? distanceKm;
  final int? durationMinutes;
  final int? ratingByRider;
  final int? ratingByDriver;
  final DateTime createdAt;
  final DateTime? driverAcceptedAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime updatedAt;

  const Ride({
    required this.id,
    required this.riderId,
    this.driverId,
    required this.status,
    required this.pickupLocation,
    required this.destinationLocation,
    this.pickupAddress,
    this.destinationAddress,
    this.estimatedFare,
    this.actualFare,
    this.distanceKm,
    this.durationMinutes,
    this.ratingByRider,
    this.ratingByDriver,
    required this.createdAt,
    this.driverAcceptedAt,
    this.startedAt,
    this.completedAt,
    required this.updatedAt,
  });

  /// Convert Ride to JSON for API calls
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'rider_id': riderId,
      'driver_id': driverId,
      'status': status.toJson(),
      'pickup_location':
          'POINT(${pickupLocation.longitude} ${pickupLocation.latitude})',
      'destination_location':
          'POINT(${destinationLocation.longitude} ${destinationLocation.latitude})',
      'pickup_address': pickupAddress,
      'destination_address': destinationAddress,
      'estimated_fare': estimatedFare,
      'actual_fare': actualFare,
      'distance_km': distanceKm,
      'duration_minutes': durationMinutes,
      'rating_by_rider': ratingByRider,
      'rating_by_driver': ratingByDriver,
      'created_at': createdAt.toIso8601String(),
      'driver_accepted_at': driverAcceptedAt?.toIso8601String(),
      'started_at': startedAt?.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Create Ride from JSON response
  factory Ride.fromJson(Map<String, dynamic> json) {
    LatLng parseLocation(dynamic location) {
      if (location == null) return const LatLng(0, 0);

      try {
        if (location is Map<String, dynamic>) {
          // Handle GeoJSON format
          if (location.containsKey('coordinates')) {
            final coords = location['coordinates'] as List;
            return LatLng(coords[1] as double, coords[0] as double);
          }
        }
      } catch (_) {}

      return const LatLng(0, 0);
    }

    return Ride(
      id: json['id'] as String? ?? '',
      riderId: json['rider_id'] as String? ?? '',
      driverId: json['driver_id'] as String?,
      status: RideStatus.fromString(json['status'] as String? ?? 'searching'),
      pickupLocation: parseLocation(json['pickup_location']),
      destinationLocation: parseLocation(json['destination_location']),
      pickupAddress: json['pickup_address'] as String?,
      destinationAddress: json['destination_address'] as String?,
      estimatedFare: (json['estimated_fare'] as num?)?.toDouble(),
      actualFare: (json['actual_fare'] as num?)?.toDouble(),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      durationMinutes: json['duration_minutes'] as int?,
      ratingByRider: json['rating_by_rider'] as int?,
      ratingByDriver: json['rating_by_driver'] as int?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      driverAcceptedAt: json['driver_accepted_at'] != null
          ? DateTime.parse(json['driver_accepted_at'] as String)
          : null,
      startedAt: json['started_at'] != null
          ? DateTime.parse(json['started_at'] as String)
          : null,
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.now(),
    );
  }

  /// Create a copy of Ride with modified fields
  Ride copyWith({
    String? id,
    String? riderId,
    String? driverId,
    RideStatus? status,
    LatLng? pickupLocation,
    LatLng? destinationLocation,
    String? pickupAddress,
    String? destinationAddress,
    double? estimatedFare,
    double? actualFare,
    double? distanceKm,
    int? durationMinutes,
    int? ratingByRider,
    int? ratingByDriver,
    DateTime? createdAt,
    DateTime? driverAcceptedAt,
    DateTime? startedAt,
    DateTime? completedAt,
    DateTime? updatedAt,
  }) {
    return Ride(
      id: id ?? this.id,
      riderId: riderId ?? this.riderId,
      driverId: driverId ?? this.driverId,
      status: status ?? this.status,
      pickupLocation: pickupLocation ?? this.pickupLocation,
      destinationLocation: destinationLocation ?? this.destinationLocation,
      pickupAddress: pickupAddress ?? this.pickupAddress,
      destinationAddress: destinationAddress ?? this.destinationAddress,
      estimatedFare: estimatedFare ?? this.estimatedFare,
      actualFare: actualFare ?? this.actualFare,
      distanceKm: distanceKm ?? this.distanceKm,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      ratingByRider: ratingByRider ?? this.ratingByRider,
      ratingByDriver: ratingByDriver ?? this.ratingByDriver,
      createdAt: createdAt ?? this.createdAt,
      driverAcceptedAt: driverAcceptedAt ?? this.driverAcceptedAt,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
