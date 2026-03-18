import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/location_provider.dart';
import '../providers/ride_providers.dart';
import '../models/user_role.dart';
import 'offer_negotiation_screen.dart';

class DriverDashboard extends ConsumerStatefulWidget {
  const DriverDashboard({Key? key}) : super(key: key);

  @override
  ConsumerState<DriverDashboard> createState() => _DriverDashboardState();
}

class _DriverDashboardState extends ConsumerState<DriverDashboard> {
  bool _isOnline = false;
  String? _acceptedRideId;
  final _fareController = TextEditingController();
  Timer? _refreshTimer;
  Timer? _locationTimer;
  // Last known location updated to DB
  DateTime? _lastLocationUpdate;

  @override
  void initState() {
    super.initState();
    // Auto-refresh incoming rides every 5 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      final authState = ref.read(authProvider);
      final userId = authState.user?.id ?? '';
      if (userId.isNotEmpty && _isOnline) {
        ref.refresh(incomingRidesProvider(userId));
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _locationTimer?.cancel();
    _fareController.dispose();
    super.dispose();
  }

  // ── Location broadcasting ──────────────────────────────────────────────

  void _startLocationBroadcasting() {
    _locationTimer?.cancel();
    // Broadcast location every 3 seconds while online
    _locationTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!_isOnline || !mounted) return;
      final authState = ref.read(authProvider);
      final driverId = authState.user?.id;
      if (driverId == null) return;

      try {
        final locationService = ref.read(locationServiceProvider);
        final location = await locationService.getCurrentLocation();
        if (location != null) {
          final supabase = ref.read(supabaseServiceProvider);
          await supabase.updateDriverLocation(
            driverId: driverId,
            newLocation: location,
          );
          _lastLocationUpdate = DateTime.now();
          print('[DRIVER] Location updated: ${location.latitude}, ${location.longitude}');
        }
      } catch (e) {
        print('[DRIVER] Location update error: $e');
      }
    });
  }

  void _stopLocationBroadcasting() {
    _locationTimer?.cancel();
    _locationTimer = null;
    _lastLocationUpdate = null;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final userId = authState.user?.id ?? '';
    final profileState = ref.watch(profileProvider(userId));
    final userName = profileState.profile?['name'] ?? 'Driver';
    final rating = profileState.profile?['rating'] ?? 5.0;
    final totalRides = profileState.profile?['total_rides'] ?? 0;

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 249, 244, 232),
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              children: [
                // Online/Offline toggle
                Container(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        'Hello, $userName! 👋',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 20),
                      GestureDetector(
                        onTap: () {
                          final newOnline = !_isOnline;
                          setState(() => _isOnline = newOnline);
                          if (newOnline) {
                            _startLocationBroadcasting();
                          } else {
                            _stopLocationBroadcasting();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 40, vertical: 24),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isOnline
                                ? Colors.green
                                : Colors.grey.shade300,
                            boxShadow: [
                              BoxShadow(
                                color: (_isOnline
                                        ? Colors.green
                                        : Colors.grey)
                                    .withOpacity(0.3),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _isOnline
                                    ? Icons.check_circle
                                    : Icons.cancel,
                                size: 48,
                                color: Colors.white,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _isOnline ? 'ONLINE' : 'OFFLINE',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Tap to toggle availability',
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 12),
                      ),
                      // Location broadcast indicator
                      if (_isOnline)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: Colors.green,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Broadcasting location',
                                style: TextStyle(
                                    color: Colors.green.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                // Stats section
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          icon: Icons.star,
                          label: 'Rating',
                          value: rating.toStringAsFixed(1),
                          color: Colors.amber,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          icon: Icons.directions_car,
                          label: 'Rides',
                          value: totalRides.toString(),
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          icon: Icons.attach_money,
                          label: 'Earnings',
                          value: '\$0',
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),

                // Ride requests section
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Incoming Requests',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                    fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            icon: const Icon(Icons.refresh),
                            onPressed: () {
                              ref.refresh(
                                  incomingRidesProvider(userId));
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_isOnline)
                        _buildIncomingRequests(userId)
                      else
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(Icons.hourglass_empty,
                                    size: 48, color: Colors.grey),
                                const SizedBox(height: 12),
                                const Text(
                                  'Go online to receive requests',
                                  style: TextStyle(
                                      color: Colors.grey,
                                      fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Recent activity section
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recent Activity',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Center(
                          child: Text(
                            'No recent rides',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: PopupMenuButton(
              itemBuilder: (context) => [
                PopupMenuItem(
                  child: const Text('Switch to Rider'),
                  onTap: () => _switchRole(UserRole.rider),
                ),
                PopupMenuItem(
                  child: const Text('Sign Out'),
                  onTap: () {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      final ref = ProviderScope.containerOf(context,
                          listen: false);
                      ref.read(authProvider.notifier).signOut();
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingRequests(String driverId) {
    final incomingRides = ref.watch(incomingRidesProvider(driverId));

    return incomingRides.when(
      loading: () =>
          const Center(child: CircularProgressIndicator()),
      error: (err, stack) =>
          Center(child: Text('Error: $err')),
      data: (rides) {
        if (rides.isEmpty) {
          return const Text(
            'Waiting for ride requests...',
            style: TextStyle(color: Colors.grey, fontSize: 14),
          );
        }

        return Column(
          children: rides.map((ride) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.blue.shade200),
                borderRadius: BorderRadius.circular(12),
                color: Colors.blue.shade50,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on,
                          color: Colors.green, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ride.pickupAddress ?? 'Pickup location',
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.flag,
                          color: Colors.red, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ride.destinationAddress ?? 'Destination',
                          style:
                              const TextStyle(fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () =>
                              _declineRide(ride.id),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade100,
                            foregroundColor: Colors.red,
                          ),
                          child: const Text('Decline'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () =>
                              _acceptRide(ride.id, driverId),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Accept'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Future<void> _acceptRide(String rideId, String driverId) async {
    await ref.read(rideRequestProvider.notifier).acceptRide(
          rideId: rideId,
          driverId: driverId,
        );
    if (mounted) {
      setState(() => _acceptedRideId = rideId);
      _fareController.clear();
      _showFareOfferDialog(rideId, driverId);
    }
  }

  void _showFareOfferDialog(String rideId, String driverId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Enter Your Fare Offer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'How much do you want to charge for this ride?'),
            const SizedBox(height: 16),
            TextField(
              controller: _fareController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'Enter fare amount',
                prefix: const Text('\$ '),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final fare = double.tryParse(_fareController.text);
              if (fare == null || fare <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content:
                          Text('Please enter a valid amount')),
                );
                return;
              }
              _submitFareOffer(rideId, driverId, fare);
              Navigator.pop(context);
            },
            child: const Text('Submit Offer'),
          ),
        ],
      ),
    );
  }

  Future<void> _submitFareOffer(
      String rideId, String driverId, double fare) async {
    try {
      await ref.read(rideRequestProvider.notifier).sendFareOffer(
            rideId: rideId,
            driverId: driverId,
            amount: fare,
          );
      if (mounted) {
        setState(() => _acceptedRideId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Offer of \$$fare sent to rider!')),
        );

        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OfferNegotiationScreen(
                  rideId: rideId,
                  isDriver: true,
                ),
              ),
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error sending offer: $e')),
        );
      }
    }
  }

  Future<void> _declineRide(String rideId) async {
    await ref.read(rideRequestProvider.notifier).declineRide(rideId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride declined')),
      );
    }
  }

  void _switchRole(UserRole newRole) {
    _stopLocationBroadcasting();
    final authState = ref.read(authProvider);
    final userId = authState.user?.id ?? '';
    ref.read(profileProvider(userId).notifier).updateRole(newRole);
  }
}
