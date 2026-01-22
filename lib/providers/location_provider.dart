import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class LocationService {
  Future<LatLng?> getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('[LOCATION] Location services disabled');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('[LOCATION] Location permissions denied');
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        print('[LOCATION] Location permissions permanently denied');
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      
      return LatLng(position.latitude, position.longitude);
    } catch (e) {
      print('[LOCATION] Error getting location: $e');
      return null;
    }
  }

  Stream<LatLng> watchLocation() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
      ),
    ).map((position) => LatLng(position.latitude, position.longitude));
  }
}

// Provider for location service
final locationServiceProvider = Provider((ref) {
  return LocationService();
});

// Provider for current location (one-time fetch)
final currentLocationProvider = FutureProvider((ref) async {
  final locationService = ref.watch(locationServiceProvider);
  return await locationService.getCurrentLocation() ?? 
    const LatLng(37.7749, -122.4194); // Default to San Francisco
});

// Provider for location stream (continuous updates)
final locationStreamProvider = StreamProvider((ref) {
  final locationService = ref.watch(locationServiceProvider);
  return locationService.watchLocation();
});
