import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:async';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/location_provider.dart';
import '../providers/ride_providers.dart';
import '../models/user_role.dart';
import 'offer_negotiation_screen.dart';
import 'active_ride_screen.dart';

class RiderDashboard extends ConsumerStatefulWidget {
  const RiderDashboard({Key? key}) : super(key: key);

  @override
  ConsumerState<RiderDashboard> createState() => _RiderDashboardState();
}

class _RiderDashboardState extends ConsumerState<RiderDashboard> {
  late GoogleMapController mapController;
  LatLng? currentLocation;
  LatLng? destinationLocation;
  String pickupAddress = 'Current location';
  String destinationAddress = 'Select destination';
  bool _showRequestFlow = false;
  Timer? _refreshTimer;
  Set<String> _seenOfferIds = {};
  // Tracks whether we've already navigated to the active ride screen
  bool _navigatingToTracking = false;

  @override
  void initState() {
    super.initState();
    // Auto-refresh offers every 5 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      final rideRequestState = ref.read(rideRequestProvider);
      final currentRideId = (rideRequestState as RideRequestState).ride?.id;

      if (currentRideId != null && _showRequestFlow) {
        ref.refresh(fareOffersProvider(currentRideId));
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final userId = authState.user?.id ?? '';
    final profileState = ref.watch(profileProvider(userId));

    final currentLocationAsync = ref.watch(currentLocationProvider);

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 249, 244, 232),
      body: Stack(
        children: [
          currentLocationAsync.when(
            loading: () =>
                const Center(child: CircularProgressIndicator()),
            error: (err, stack) =>
                Center(child: Text('Error: $err')),
            data: (location) {
              currentLocation = location;
              return _buildWebLayout(userId, location);
            },
          ),
          Positioned(
            top: 16,
            right: 16,
            child: PopupMenuButton(
              itemBuilder: (context) => [
                PopupMenuItem(
                  child: const Text('Switch to Driver'),
                  onTap: () => _switchRole(UserRole.driver),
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

  Widget _buildWebLayout(String userId, LatLng location) {
    return Column(
      children: [
        // Location display at top
        Container(
          color: Colors.grey.shade100,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('📍 Pickup: $pickupAddress',
                  style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 8),
              Text('📍 Destination: $destinationAddress',
                  style: const TextStyle(fontSize: 14)),
            ],
          ),
        ),
        // Ride request form
        Expanded(
          child: SingleChildScrollView(
            child: _showRequestFlow
                ? _buildRideRequestFlow(userId)
                : _buildLocationSelection(location),
          ),
        ),
      ],
    );
  }

  Widget _buildLocationSelection(LatLng currentLocation) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Where are you going?',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              border: Border.all(
                  color: destinationLocation != null
                      ? Colors.green
                      : const Color.fromARGB(255, 166, 123, 91)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              leading:
                  const Icon(Icons.location_on, color: Colors.green),
              title: const Text('Pickup'),
              subtitle: Text(pickupAddress),
              trailing:
                  const Icon(Icons.check, color: Colors.green),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () {
              setState(() {
                destinationLocation =
                    LatLng(37.7749 - 0.01, -122.4194 + 0.01);
                destinationAddress = 'Market Street, SF';
              });
            },
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: destinationLocation != null
                      ? Colors.green
                      : const Color.fromARGB(255, 166, 123, 91),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                leading: Icon(
                  Icons.location_on,
                  color: destinationLocation != null
                      ? Colors.red
                      : Colors.grey,
                ),
                title: const Text('Where to?'),
                subtitle: Text(destinationAddress),
                trailing: Icon(
                  destinationLocation != null
                      ? Icons.check
                      : Icons.arrow_forward,
                  color: destinationLocation != null
                      ? Colors.green
                      : Colors.grey,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: destinationLocation != null
                  ? () => setState(() => _showRequestFlow = true)
                  : null,
              icon: const Icon(Icons.directions_car,
                  color: Colors.white),
              label: const Text('Request a Ride',
                  style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    const Color.fromARGB(255, 166, 123, 91),
                disabledBackgroundColor: Colors.grey.shade300,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildRideRequestFlow(String userId) {
    final rideRequestState = ref.watch(rideRequestProvider);
    final currentRideId =
        (rideRequestState as RideRequestState).ride?.id;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if ((rideRequestState as RideRequestState).isLoading) ...[
            const Center(
              child: Column(
                children: [
                  SizedBox(
                    width: 50,
                    height: 50,
                    child: CircularProgressIndicator(),
                  ),
                  SizedBox(height: 16),
                  Text('Finding nearby drivers...',
                      style: TextStyle(fontSize: 16)),
                ],
              ),
            ),
          ] else if (currentRideId != null) ...[
            _buildIncomingOffersSection(currentRideId),
          ] else if ((rideRequestState as RideRequestState).error !=
              null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                      'Error: ${(rideRequestState as RideRequestState).error}',
                      style:
                          TextStyle(color: Colors.red.shade900)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () =>
                        setState(() => _showRequestFlow = false),
                    child: const Text('Back'),
                  ),
                ],
              ),
            ),
          ] else ...[
            Text('Confirm your ride',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            _buildRideDetailCard(
                'Pickup', pickupAddress, Colors.green),
            const SizedBox(height: 12),
            _buildRideDetailCard(
                'Destination', destinationAddress, Colors.red),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: () {
                  ref
                      .read(rideRequestProvider.notifier)
                      .requestRide(
                        riderId: userId,
                        pickupLocation: currentLocation!,
                        destinationLocation: destinationLocation!,
                        pickupAddress: pickupAddress,
                        destinationAddress: destinationAddress,
                      );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      const Color.fromARGB(255, 166, 123, 91),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Confirm and Request Ride',
                    style: TextStyle(
                        fontSize: 16, color: Colors.white)),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: OutlinedButton(
                onPressed: () =>
                    setState(() => _showRequestFlow = false),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Cancel'),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildRideDetailCard(
      String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.location_on, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 12, color: Colors.grey)),
                Text(value,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _switchRole(UserRole newRole) {
    final authState = ref.read(authProvider);
    final userId = authState.user?.id ?? '';
    ref.read(profileProvider(userId).notifier).updateRole(newRole);
  }

  void _showOfferNotificationDialog(
      Map<String, dynamic> offer, String rideId) {
    final amount = offer['amount'];
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('🎉 Driver Offer!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Column(
                children: [
                  Text(
                    '\$$amount',
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('for your ride',
                      style: TextStyle(
                          color: Colors.grey, fontSize: 14)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'A driver has offered a price for your ride. You can accept or make a counter-offer.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OfferNegotiationScreen(
                    rideId: rideId,
                    isDriver: false,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue),
            child: const Text('View & Respond'),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingOffersSection(String rideId) {
    final offersStream = ref.watch(fareOffersProvider(rideId));
    final rideState = ref.watch(rideRequestProvider) as RideRequestState;

    return offersStream.when(
      loading: () =>
          const Center(child: CircularProgressIndicator()),
      error: (err, stack) {
        print('[RIDER] Error fetching offers: $err');
        return Center(child: Text('Error loading offers: $err'));
      },
      data: (offers) {
        print('[RIDER] Received ${offers.length} offers for ride $rideId');

        // ── Detect accepted offer → show active ride card ──────────
        final acceptedOffer = offers.firstWhere(
          (o) =>
              o['status'] == 'accepted' && o['offered_by'] == 'driver',
          orElse: () => <String, dynamic>{},
        );

        if (acceptedOffer.isNotEmpty && !_navigatingToTracking) {
          final driverId = acceptedOffer['driver_id'] as String?;
          if (driverId != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || _navigatingToTracking) return;
              setState(() => _navigatingToTracking = true);
            });
            // Show the accepted-ride tracking card immediately
            return _buildActiveRideCard(rideId, acceptedOffer, rideState);
          }
        }

        // If already in navigating-to-tracking mode but haven't navigated
        if (_navigatingToTracking &&
            acceptedOffer.isNotEmpty) {
          final driverId = acceptedOffer['driver_id'] as String?;
          if (driverId != null) {
            return _buildActiveRideCard(rideId, acceptedOffer, rideState);
          }
        }

        // Show popup for new pending offers
        WidgetsBinding.instance.addPostFrameCallback((_) {
          for (var offer in offers) {
            final offerId = offer['id'];
            final offerStatus = offer['status'];
            if (!_seenOfferIds.contains(offerId) &&
                offerStatus == 'pending') {
              _seenOfferIds.add(offerId);
              _showOfferNotificationDialog(offer, rideId);
            }
          }
        });

        if (offers.isEmpty) {
          return Column(
            children: [
              Text(
                'Ride Request Posted',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.hourglass_empty,
                        size: 48, color: Colors.blue),
                    SizedBox(height: 12),
                    Text(
                      'Waiting for driver offers...',
                      style: TextStyle(fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () =>
                      setState(() => _showRequestFlow = false),
                  child: const Text('Cancel Request'),
                ),
              ),
            ],
          );
        }

        return Column(
          children: [
            Text(
              'Driver Offers',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            ...offers
                .where((o) => o['status'] == 'pending')
                .map((offer) => _buildOfferCard(offer, rideId))
                .toList(),
            const SizedBox(height: 20),
          ],
        );
      },
    );
  }

  // ── Active ride card (offer accepted, driver is on the way) ────────────
  Widget _buildActiveRideCard(
    String rideId,
    Map<String, dynamic> acceptedOffer,
    RideRequestState rideState,
  ) {
    final driverId = acceptedOffer['driver_id'] as String;
    final amount = acceptedOffer['amount'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header with green badge
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.green.shade300),
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle,
                  color: Colors.green, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Ride Confirmed! Driver is on the way.',
                  style: TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              if (amount != null)
                Text(
                  '\$$amount',
                  style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Driver location stream for preview info
        _buildDriverPreview(driverId),

        const SizedBox(height: 16),

        // Track Driver button
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            icon: const Icon(Icons.my_location, color: Colors.white),
            label: const Text('Track Driver Live',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ActiveRideScreen(
                    rideId: rideId,
                    driverId: driverId,
                    riderLocation: currentLocation ??
                        const LatLng(37.7749, -122.4194),
                    pickupLocation: currentLocation ??
                        const LatLng(37.7749, -122.4194),
                    destinationLocation: destinationLocation ??
                        const LatLng(37.7739, -122.4184),
                    pickupAddress: pickupAddress,
                    destinationAddress: destinationAddress,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color.fromARGB(255, 166, 123, 91),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Cancel ride
        SizedBox(
          width: double.infinity,
          height: 44,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.cancel_outlined, size: 18),
            label: const Text('Cancel Ride'),
            onPressed: () => _confirmCancel(rideId),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              side: const BorderSide(color: Colors.red),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDriverPreview(String driverId) {
    final driverAsync =
        ref.watch(driverLocationStreamProvider(driverId));
    return driverAsync.when(
      loading: () => const SizedBox(
        height: 60,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (driver) {
        if (driver == null) return const SizedBox.shrink();
        final name = driver.fullName.isNotEmpty
            ? driver.fullName
            : 'Your Driver';
        final vehicleInfo = [
          driver.vehicleColor,
          driver.vehicleType,
          driver.licensePlate,
        ].where((s) => s != null && s.isNotEmpty).join(' · ');

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor:
                    const Color.fromARGB(255, 166, 123, 91),
                child: Text(
                  name[0].toUpperCase(),
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15)),
                    Row(
                      children: [
                        const Icon(Icons.star,
                            color: Colors.amber, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          driver.rating.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 13),
                        ),
                        if (vehicleInfo.isNotEmpty) ...[
                          const Text('  ·  ',
                              style:
                                  TextStyle(color: Colors.grey)),
                          Flexible(
                            child: Text(
                              vehicleInfo,
                              style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              // Live indicator
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade300),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text('Live',
                        style: TextStyle(
                            color: Colors.green,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmCancel(String rideId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Ride?'),
        content: const Text(
            'Are you sure you want to cancel this ride?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep Ride')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style:
                  ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Cancel',
                  style: TextStyle(color: Colors.white))),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(rideRequestProvider.notifier).declineRide(rideId);
      setState(() {
        _showRequestFlow = false;
        _navigatingToTracking = false;
      });
    }
  }

  Widget _buildOfferCard(
      Map<String, dynamic> offer, String rideId) {
    final amount = offer['amount'];
    final offerId = offer['id'];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.green.shade200),
        borderRadius: BorderRadius.circular(12),
        color: Colors.green.shade50,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Driver Offer',
                  style: TextStyle(fontSize: 14, color: Colors.grey)),
              Text(
                '\$$amount',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    ref
                        .read(rideRequestProvider.notifier)
                        .respondToOffer(
                          offerId: offerId,
                          response: 'rejected',
                          counterAmount: null,
                        );
                  },
                  child: const Text('Reject'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    ref
                        .read(rideRequestProvider.notifier)
                        .respondToOffer(
                          offerId: offerId,
                          response: 'accepted',
                          counterAmount: null,
                        );
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green),
                  child: const Text('Accept',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
