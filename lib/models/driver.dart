import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'user_role.dart';

/// Model representing a driver in the ride-sharing app
class Driver {
  final String id;
  final String fullName;
  final bool isAvailable;
  final LatLng? location;
  final String? vehicleType;
  final String? licensePlate;
  final double rating;
  final int totalRides;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Driver({
    required this.id,
    required this.fullName,
    required this.isAvailable,
    this.location,
    this.vehicleType,
    this.licensePlate,
    this.rating = 5.0,
    this.totalRides = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Convert Driver to JSON for API calls
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'is_available': isAvailable,
      'location': location != null
          ? 'POINT(${location!.longitude} ${location!.latitude})'
          : null,
      'vehicle_type': vehicleType,
      'license_plate': licensePlate,
      'rating': rating,
      'total_rides': totalRides,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Create Driver from JSON response
  factory Driver.fromJson(Map<String, dynamic> json) {
    LatLng? location;

    // Handle PostGIS POINT format if needed
    if (json['location'] != null) {
      try {
        final locationData = json['location'] as Map<String, dynamic>;
        if (locationData.containsKey('coordinates')) {
          final coords = locationData['coordinates'] as List;
          location = LatLng(coords[1] as double, coords[0] as double);
        }
      } catch (_) {
        location = null;
      }
    }

    return Driver(
      id: json['id'] as String,
      fullName: json['full_name'] as String? ?? '',
      isAvailable: json['is_available'] as bool? ?? false,
      location: location,
      vehicleType: json['vehicle_type'] as String?,
      licensePlate: json['license_plate'] as String?,
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      totalRides: json['total_rides'] as int? ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.now(),
    );
  }

  /// Create a copy of Driver with modified fields
  Driver copyWith({
    String? id,
    String? fullName,
    bool? isAvailable,
    LatLng? location,
    String? vehicleType,
    String? licensePlate,
    double? rating,
    int? totalRides,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Driver(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      isAvailable: isAvailable ?? this.isAvailable,
      location: location ?? this.location,
      vehicleType: vehicleType ?? this.vehicleType,
      licensePlate: licensePlate ?? this.licensePlate,
      rating: rating ?? this.rating,
      totalRides: totalRides ?? this.totalRides,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
