import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../providers/ride_providers.dart';
import '../services/supabase_service.dart';
import '../models/ride.dart';
import '../models/driver.dart';

class ActiveRideScreen extends ConsumerStatefulWidget {
  final String rideId;
  final String driverId;
  final LatLng riderLocation;
  final LatLng pickupLocation;
  final LatLng destinationLocation;
  final String? pickupAddress;
  final String? destinationAddress;

  const ActiveRideScreen({
    Key? key,
    required this.rideId,
    required this.driverId,
    required this.riderLocation,
    required this.pickupLocation,
    required this.destinationLocation,
    this.pickupAddress,
    this.destinationAddress,
  }) : super(key: key);

  @override
  ConsumerState<ActiveRideScreen> createState() => _ActiveRideScreenState();
}

class _ActiveRideScreenState extends ConsumerState<ActiveRideScreen> {
  GoogleMapController? _mapController;
  bool _hasMarkedArrived = false;
  bool _mapError = false;

  // Haversine distance in meters
  double _distanceMeters(LatLng a, LatLng b) {
    const R = 6371000.0;
    final lat1 = a.latitude * pi / 180;
    final lat2 = b.latitude * pi / 180;
    final dLat = (b.latitude - a.latitude) * pi / 180;
    final dLon = (b.longitude - a.longitude) * pi / 180;
    final sinLat = sin(dLat / 2);
    final sinLon = sin(dLon / 2);
    final aa = (sinLat * sinLat + cos(lat1) * cos(lat2) * sinLon * sinLon)
        .clamp(0.0, 1.0);
    return R * 2 * atan2(sqrt(aa), sqrt(1 - aa));
  }

  int _etaMinutes(double meters) {
    // Average 30 km/h city speed = 500 m/min
    return max(1, (meters / 500).ceil());
  }

  String _statusMessage(Driver? driver, double? distMeters) {
    if (driver == null) return 'Finding your driver...';
    if (driver.location == null) return 'Driver is on the way...';
    final dist = distMeters ?? 0;
    if (dist < 50) {
      return 'Driver has arrived!';
    }
    final eta = _etaMinutes(dist);
    if (eta <= 2) {
      final vehicle = [driver.vehicleType, driver.vehicleColor]
          .where((s) => s != null && s.isNotEmpty)
          .join(' ');
      final plate = driver.licensePlate ?? '';
      return 'Driver arriving in $eta min — look for ${vehicle.isNotEmpty ? vehicle : 'your driver'}${plate.isNotEmpty ? ' ($plate)' : ''}';
    }
    return 'Driver arriving in $eta minutes';
  }

  Set<Marker> _buildMarkers(LatLng? driverLoc, String driverName) {
    return {
      Marker(
        markerId: const MarkerId('rider'),
        position: widget.riderLocation,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        infoWindow: const InfoWindow(title: 'You'),
      ),
      Marker(
        markerId: const MarkerId('pickup'),
        position: widget.pickupLocation,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: InfoWindow(
          title: 'Pickup',
          snippet: widget.pickupAddress,
        ),
      ),
      Marker(
        markerId: const MarkerId('destination'),
        position: widget.destinationLocation,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: InfoWindow(
          title: 'Destination',
          snippet: widget.destinationAddress,
        ),
      ),
      if (driverLoc != null)
        Marker(
          markerId: const MarkerId('driver'),
          position: driverLoc,
          icon:
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
          infoWindow: InfoWindow(title: driverName, snippet: 'Your Driver'),
        ),
    };
  }

  void _fitMap(LatLng driverLoc) {
    if (_mapController == null) return;
    final lats = [
      driverLoc.latitude,
      widget.pickupLocation.latitude,
      widget.riderLocation.latitude
    ];
    final lngs = [
      driverLoc.longitude,
      widget.pickupLocation.longitude,
      widget.riderLocation.longitude
    ];
    _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(lats.reduce(min) - 0.005, lngs.reduce(min) - 0.005),
          northeast: LatLng(lats.reduce(max) + 0.005, lngs.reduce(max) + 0.005),
        ),
        72,
      ),
    );
  }

  Future<void> _cancelRide(double? distMeters) async {
    final eta = distMeters != null ? _etaMinutes(distMeters) : 99;
    final isClose = eta <= 2;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Ride?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isClose)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Colors.orange.shade700),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Your driver is almost here! A cancellation fee may apply.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            const Text('Are you sure you want to cancel this ride?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Ride'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Cancel Ride',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final supabase = ref.read(supabaseServiceProvider);
        await supabase.cancelRide(widget.rideId);
        if (mounted) Navigator.pop(context);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error cancelling ride: $e')),
          );
        }
      }
    }
  }

  void _showContactDialog(Driver? driver) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Contact ${driver?.fullName ?? 'Driver'}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading:
                  const Icon(Icons.phone_outlined, color: Colors.green),
              title: const Text('Call Driver'),
              subtitle: Text(driver?.phone ?? 'Phone not available'),
              onTap: driver?.phone != null
                  ? () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text('Calling ${driver!.phone}...')),
                      );
                    }
                  : null,
            ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline,
                  color: Colors.blue),
              title: const Text('Chat'),
              subtitle: const Text('In-app messaging — coming soon'),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Chat feature coming soon!')),
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final driverAsync = ref.watch(driverLocationStreamProvider(widget.driverId));

    return driverAsync.when(
      loading: () => _buildScaffold(null, null),
      error: (err, _) => _buildScaffold(null, null),
      data: (driver) {
        double? dist;
        if (driver?.location != null) {
          dist =
              _distanceMeters(driver!.location!, widget.pickupLocation);

          // Auto-update status to driver_arrived once within 50 m
          if (dist < 50 && !_hasMarkedArrived) {
            _hasMarkedArrived = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final supabase = ref.read(supabaseServiceProvider);
              supabase
                  .updateRideStatus(
                      rideId: widget.rideId,
                      status: RideStatus.driverArrived)
                  .catchError((_) {});
            });
          }

          // Fit map to show driver + pickup + rider
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_mapController != null) _fitMap(driver!.location!);
          });
        }
        return _buildScaffold(driver, dist);
      },
    );
  }

  Widget _buildScaffold(Driver? driver, double? distMeters) {
    final isArrived = distMeters != null && distMeters < 50;
    final status = _statusMessage(driver, distMeters);
    final statusColor = isArrived
        ? Colors.green
        : const Color.fromARGB(255, 166, 123, 91);

    return PopScope(
      canPop: true,
      child: Scaffold(
        body: Stack(
          children: [
            // ── MAP ──────────────────────────────────────────────────────
            Positioned.fill(
              bottom: 220,
              child: _mapError
                  ? _buildMapFallback(driver, distMeters)
                  : Builder(builder: (_) {
                      try {
                        return GoogleMap(
                          initialCameraPosition: CameraPosition(
                            target: driver?.location ??
                                widget.pickupLocation,
                            zoom: 15,
                          ),
                          markers: _buildMarkers(
                              driver?.location,
                              driver?.fullName ?? 'Driver'),
                          onMapCreated: (c) {
                            _mapController = c;
                            if (driver?.location != null) {
                              _fitMap(driver!.location!);
                            }
                          },
                          myLocationButtonEnabled: false,
                          zoomControlsEnabled: false,
                          mapToolbarEnabled: false,
                        );
                      } catch (e) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) setState(() => _mapError = true);
                        });
                        return _buildMapFallback(driver, distMeters);
                      }
                    }),
            ),

            // ── STATUS BAR ───────────────────────────────────────────────
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                    16,
                    MediaQuery.of(context).padding.top + 10,
                    16,
                    12),
                decoration: BoxDecoration(
                  color: statusColor,
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 4)
                  ],
                ),
                child: Row(
                  children: [
                    Icon(
                      isArrived
                          ? Icons.check_circle_outline
                          : Icons.directions_car,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        status,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── BOTTOM CARD ──────────────────────────────────────────────
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _buildDriverCard(driver, distMeters, isArrived),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapFallback(Driver? driver, double? distMeters) {
    return Container(
      color: Colors.grey.shade200,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              'Map unavailable',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
            ),
            if (driver?.location != null && distMeters != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${(distMeters / 1000).toStringAsFixed(1)} km away',
                  style:
                      TextStyle(color: Colors.grey.shade500, fontSize: 14),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDriverCard(
      Driver? driver, double? distMeters, bool isArrived) {
    final name = driver?.fullName.isNotEmpty == true
        ? driver!.fullName
        : 'Your Driver';
    final initial =
        name.isNotEmpty ? name[0].toUpperCase() : 'D';
    final rating = driver?.rating.toStringAsFixed(1) ?? '5.0';
    final vehicle = [driver?.vehicleColor, driver?.vehicleType]
        .where((s) => s != null && s.isNotEmpty)
        .join(' ');
    final plate = driver?.licensePlate ?? '';
    final vehicleInfo = [
      if (vehicle.isNotEmpty) vehicle,
      if (plate.isNotEmpty) plate,
    ].join(' · ');

    return Container(
      height: 220,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
              color: Colors.black26,
              blurRadius: 8,
              offset: Offset(0, -2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Driver info row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor:
                    const Color.fromARGB(255, 166, 123, 91),
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.star,
                            color: Colors.amber, size: 15),
                        const SizedBox(width: 4),
                        Text(
                          rating,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600),
                        ),
                        if (vehicleInfo.isNotEmpty) ...[
                          const Text('  ·  ',
                              style: TextStyle(color: Colors.grey)),
                          Flexible(
                            child: Text(
                              vehicleInfo,
                              style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              // Contact buttons
              IconButton(
                icon: const Icon(Icons.phone_outlined),
                color: const Color.fromARGB(255, 166, 123, 91),
                onPressed: () => _showContactDialog(driver),
                tooltip: 'Call / Chat',
              ),
              IconButton(
                icon: const Icon(Icons.chat_bubble_outline),
                color: const Color.fromARGB(255, 166, 123, 91),
                onPressed: () => _showContactDialog(driver),
                tooltip: 'Chat',
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Distance / arrival status
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isArrived
                  ? Colors.green.shade50
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  isArrived
                      ? Icons.check_circle_outline
                      : Icons.near_me_outlined,
                  size: 16,
                  color: isArrived ? Colors.green : Colors.grey.shade600,
                ),
                const SizedBox(width: 8),
                Text(
                  isArrived
                      ? 'Driver is at the pickup location'
                      : distMeters != null
                          ? '${(distMeters / 1000).toStringAsFixed(1)} km away  ·  ETA ${_etaMinutes(distMeters)} min'
                          : 'Calculating route...',
                  style: TextStyle(
                    fontSize: 13,
                    color: isArrived
                        ? Colors.green.shade700
                        : Colors.grey.shade700,
                    fontWeight: isArrived
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),

          const Spacer(),

          // Cancel button
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.cancel_outlined, size: 18),
              label: const Text('Cancel Ride'),
              onPressed: () => _cancelRide(distMeters),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
