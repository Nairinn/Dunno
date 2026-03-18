import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/ride.dart';
import '../models/driver.dart';
import '../providers/ride_providers.dart';
import '../services/supabase_service.dart';

/// Example rider screen showing how to use the ride-sharing components
class RiderHomeScreen extends ConsumerStatefulWidget {
  const RiderHomeScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<RiderHomeScreen> createState() => _RiderHomeScreenState();
}

class _RiderHomeScreenState extends ConsumerState<RiderHomeScreen> {
  late GoogleMapController mapController;
  LatLng? _userLocation;
  LatLng? _destinationLocation;

  @override
  Widget build(BuildContext context) {
    final currentRide = ref.watch(currentRideProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Request a Ride'),
        elevation: 0,
      ),
      body: currentRide.when(
        data: (ride) {
          if (ride == null) {
            return _buildRideRequestUI();
          }
          return _buildRideTrackingUI(ride);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => _buildErrorUI(error),
      ),
    );
  }

  /// UI for requesting a ride
  Widget _buildRideRequestUI() {
    return SingleChildScrollView(
      child: Column(
        children: [
          // Map preview
          Container(
            height: 300,
            color: Colors.grey[300],
            child: GoogleMap(
              initialCameraPosition: const CameraPosition(
                target: LatLng(40.7128, -74.0060),
                zoom: 12,
              ),
              onMapCreated: (controller) {
                mapController = controller;
              },
              markers: {
                if (_userLocation != null)
                  Marker(
                    markerId: const MarkerId('pickup'),
                    position: _userLocation!,
                    infoWindow: const InfoWindow(title: 'Pickup'),
                  ),
                if (_destinationLocation != null)
                  Marker(
                    markerId: const MarkerId('destination'),
                    position: _destinationLocation!,
                    infoWindow: const InfoWindow(title: 'Destination'),
                  ),
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                // Pickup location
                ListTile(
                  leading: const Icon(Icons.location_on),
                  title: const Text('Pickup Location'),
                  subtitle: Text(
                    _userLocation?.toString() ?? 'Select location',
                  ),
                  onTap: () {
                    // TODO: Implement location picker
                  },
                ),
                // Destination location
                ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: const Text('Destination'),
                  subtitle: Text(
                    _destinationLocation?.toString() ?? 'Select location',
                  ),
                  onTap: () {
                    // TODO: Implement location picker
                  },
                ),
                const SizedBox(height: 24),
                // Request ride button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _userLocation != null &&
                            _destinationLocation != null
                        ? () => _requestRide()
                        : null,
                    child: const Text('Request Ride'),
                  ),
                ),
                const SizedBox(height: 16),
                // Nearby drivers preview
                _buildNearbyDriversPreview(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Widget showing nearby drivers
  Widget _buildNearbyDriversPreview() {
    if (_userLocation == null) {
      return const SizedBox();
    }

    final nearbyDrivers = ref.watch(
      nearbyDriversProvider(
        _NearbyDriversParams(
          location: _userLocation!,
          radiusInMeters: 5000,
        ),
      ),
    );

    return nearbyDrivers.when(
      data: (drivers) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Available Drivers Near You',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (drivers.isEmpty)
            const Text('No drivers available in your area')
          else
            SizedBox(
              height: 150,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: drivers.length,
                itemBuilder: (context, index) {
                  final driver = drivers[index];
                  return _buildDriverCard(driver);
                },
              ),
            ),
        ],
      ),
      loading: () =>
          const SizedBox(height: 50, child: CircularProgressIndicator()),
      error: (error, stack) => Text('Error loading drivers: $error'),
    );
  }

  /// Individual driver card
  Widget _buildDriverCard(Driver driver) {
    return Card(
      margin: const EdgeInsets.only(right: 8),
      child: Container(
        width: 120,
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            CircleAvatar(
              child: Text(driver.fullName.isNotEmpty
                  ? driver.fullName[0].toUpperCase()
                  : '?'),
            ),
            const SizedBox(height: 4),
            Text(
              driver.fullName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text('⭐ ${driver.rating.toStringAsFixed(1)}'),
            Text(driver.vehicleType ?? 'Unknown'),
          ],
        ),
      ),
    );
  }

  /// UI for tracking active ride
  Widget _buildRideTrackingUI(Ride ride) {
    return Column(
      children: [
        // Map with driver location
        Expanded(
          child: _buildRideMap(ride),
        ),
        // Ride details card
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 8,
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Status badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: _getStatusColor(ride.status),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  ride.status.value.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Driver info (if assigned)
              if (ride.driverId != null)
                _buildDriverInfo(ride)
              else
                const Text('Finding nearby drivers...'),
              const SizedBox(height: 16),
              // Ride details
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  if (ride.estimatedFare != null)
                    Column(
                      children: [
                        const Text('Estimated Fare'),
                        Text(
                          '\$${ride.estimatedFare!.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  if (ride.distanceKm != null)
                    Column(
                      children: [
                        const Text('Distance'),
                        Text(
                          '${ride.distanceKm!.toStringAsFixed(1)} km',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  if (ride.durationMinutes != null)
                    Column(
                      children: [
                        const Text('ETA'),
                        Text(
                          '${ride.durationMinutes!} min',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 16),
              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _cancelRide(ride.id),
                      child: const Text('Cancel Ride'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (ride.status == RideStatus.completed)
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => _showRatingDialog(ride.id),
                        child: const Text('Rate Ride'),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Build map showing ride tracking
  Widget _buildRideMap(Ride ride) {
    final driverLocation = ref.watch(
      driverLocationStreamProvider(ride.driverId ?? ''),
    );

    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: ride.pickupLocation,
            zoom: 13,
          ),
          markers: {
            Marker(
              markerId: const MarkerId('pickup'),
              position: ride.pickupLocation,
              infoWindow: const InfoWindow(title: 'Pickup'),
            ),
            Marker(
              markerId: const MarkerId('destination'),
              position: ride.destinationLocation,
              infoWindow: const InfoWindow(title: 'Destination'),
            ),
            if (ride.driverId != null)
              driverLocation.when(
                data: (driver) {
                  if (driver?.location != null) {
                    return Marker(
                      markerId: const MarkerId('driver'),
                      position: driver!.location!,
                      infoWindow:
                          InfoWindow(title: driver.fullName),
                      icon: BitmapDescriptor.defaultMarkerWithHue(
                        BitmapDescriptor.hueBlue,
                      ),
                    );
                  }
                  return null;
                },
                loading: () => null,
                error: (_, __) => null,
              ),
          }.whereType<Marker>().toSet(),
        ),
        // Call button
        Positioned(
          top: 16,
          right: 16,
          child: FloatingActionButton(
            mini: true,
            onPressed: () {
              // TODO: Implement call functionality
            },
            child: const Icon(Icons.call),
          ),
        ),
      ],
    );
  }

  /// Build driver information widget
  Widget _buildDriverInfo(Ride ride) {
    final driverProfile = ref.watch(
      driverProfileProvider(ride.driverId ?? ''),
    );

    return driverProfile.when(
      data: (driver) {
        if (driver == null) return const SizedBox();
        return ListTile(
          leading: CircleAvatar(
            child: Text(driver.fullName.isNotEmpty
                ? driver.fullName[0].toUpperCase()
                : '?'),
          ),
          title: Text(driver.fullName),
          subtitle: Text('⭐ ${driver.rating.toStringAsFixed(1)} • '
              '${driver.vehicleType}'),
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(8.0),
        child: CircularProgressIndicator(),
      ),
      error: (error, stack) => Text('Error: $error'),
    );
  }

  /// Build error UI
  Widget _buildErrorUI(Object error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.red),
          const SizedBox(height: 16),
          Text('Error: $error'),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              // TODO: Retry logic
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  /// Request a ride
  void _requestRide() {
    final currentRide = ref.read(currentRideProvider.notifier);
    const userId = 'user-id-123'; // Get from auth

    currentRide.requestRide(
      riderId: userId,
      pickupLocation: _userLocation!,
      destinationLocation: _destinationLocation!,
      pickupAddress: 'My Location',
      destinationAddress: 'Destination',
      estimatedFare: 12.50,
    ).catchError((e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error requesting ride: $e')),
      );
    });
  }

  /// Cancel a ride
  void _cancelRide(String rideId) {
    final currentRide = ref.read(currentRideProvider.notifier);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Ride?'),
        content: const Text('Are you sure you want to cancel this ride?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () {
              currentRide.cancelRide(rideId);
              Navigator.pop(context);
            },
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );
  }

  /// Show rating dialog
  void _showRatingDialog(String rideId) {
    int rating = 5;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rate Your Ride'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('How was your experience?'),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                return IconButton(
                  onPressed: () {
                    setState(() => rating = index + 1);
                  },
                  icon: Icon(
                    Icons.star,
                    color: index < rating ? Colors.amber : Colors.grey,
                  ),
                );
              }),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Skip'),
          ),
          TextButton(
            onPressed: () {
              final currentRide = ref.read(currentRideProvider.notifier);
              currentRide.rateRide(
                rideId: rideId,
                rating: rating,
                byDriver: false,
              );
              Navigator.pop(context);
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
  }

  /// Get color based on ride status
  Color _getStatusColor(RideStatus status) {
    switch (status) {
      case RideStatus.searching:
        return Colors.orange;
      case RideStatus.accepted:
        return Colors.blue;
      case RideStatus.driverArrived:
        return Colors.teal;
      case RideStatus.ongoing:
        return Colors.green;
      case RideStatus.completed:
        return Colors.grey;
      case RideStatus.cancelled:
        return Colors.red;
    }
  }
}
