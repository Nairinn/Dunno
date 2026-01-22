import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/ride_providers.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';

class OfferNegotiationScreen extends ConsumerStatefulWidget {
  final String rideId;
  final bool isDriver;

  const OfferNegotiationScreen({
    Key? key,
    required this.rideId,
    required this.isDriver,
  }) : super(key: key);

  @override
  ConsumerState<OfferNegotiationScreen> createState() =>
      _OfferNegotiationScreenState();
}

class _OfferNegotiationScreenState
    extends ConsumerState<OfferNegotiationScreen> {
  final _counterOfferController = TextEditingController();
  int _counterOfferCount = 0;

  @override
  void dispose() {
    _counterOfferController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offersStream = ref.watch(fareOffersProvider(widget.rideId));
    final authState = ref.watch(authProvider);
    final userId = authState.user?.id ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fare Negotiation'),
        centerTitle: true,
      ),
      body: offersStream.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) {
          print('[NEGOTIATE] Error: $err');
          return Center(child: Text('Error: $err'));
        },
        data: (offers) {
          print('[NEGOTIATE] Displaying ${offers.length} offers');
          
          if (offers.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.hourglass_empty, size: 48, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('Waiting for offers...'),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back'),
                  ),
                ],
              ),
            );
          }

          // Sort offers by creation time
          final sortedOffers = List<Map<String, dynamic>>.from(offers)
            ..sort((a, b) => (b['created_at'] as String)
                .compareTo(a['created_at'] as String));

          // Count counter-offers from rider
          _counterOfferCount = sortedOffers
              .where((offer) => offer['offered_by'] == 'rider')
              .length;

          final latestOffer = sortedOffers.first;
          final latestOfferAmount = latestOffer['amount'];
          final latestOfferBy = latestOffer['offered_by'];

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Current Offer Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: latestOfferBy == 'driver'
                          ? [Colors.blue.shade400, Colors.blue.shade600]
                          : [Colors.orange.shade400, Colors.orange.shade600],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Current Offer',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '\$$latestOfferAmount',
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'From: ${latestOfferBy == 'driver' ? 'Driver' : 'You'}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Offer History
                if (sortedOffers.length > 1) ...[
                  Text(
                    'Negotiation History',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  ...sortedOffers.asMap().entries.map((entry) {
                    final index = entry.key;
                    final offer = entry.value;
                    final amount = offer['amount'];
                    final offeredBy = offer['offered_by'];
                    final createdAt = offer['created_at'];

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: offeredBy == 'driver'
                              ? Colors.blue.shade200
                              : Colors.orange.shade200,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        color: offeredBy == 'driver'
                            ? Colors.blue.shade50
                            : Colors.orange.shade50,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: offeredBy == 'driver'
                                  ? Colors.blue
                                  : Colors.orange,
                            ),
                            child: Center(
                              child: Text(
                                '\$${amount.toString()}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  offeredBy == 'driver'
                                      ? 'Driver Offered'
                                      : 'You Counter-Offered',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Offer #${sortedOffers.length - index}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  const SizedBox(height: 32),
                ],

                // Action Buttons for Rider
                if (!widget.isDriver) ...[
                  if (_counterOfferCount < 2) ...[
                    // Counter-offer form
                    Text(
                      'Make a Counter Offer',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _counterOfferController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: 'Enter your price',
                        prefixText: '\$ ',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () => _submitCounterOffer(latestOffer['id']),
                        icon: const Icon(Icons.send),
                        label: const Text('Send Counter Offer'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                        ),
                      ),
                    ),
                  ] else ...[
                    // After 2 counter-offers
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.info, color: Colors.red.shade700, size: 32),
                          const SizedBox(height: 12),
                          Text(
                            'Maximum counter-offers reached',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.red.shade900,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'You can either accept this offer or find another driver',
                            style: TextStyle(color: Colors.red.shade700),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Back'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: latestOfferBy == 'driver'
                              ? () => _acceptOffer(latestOffer['id'])
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            disabledBackgroundColor: Colors.grey.shade300,
                          ),
                          child: const Text('Accept Offer'),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  // Driver view
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.check_circle,
                                color: Colors.green.shade700, size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Offer Status',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green.shade900,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    latestOfferBy == 'driver'
                                        ? 'Waiting for rider response...'
                                        : 'Rider has counter-offered',
                                    style:
                                        TextStyle(color: Colors.green.shade700),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Back to Dashboard'),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _submitCounterOffer(String offerId) {
    final amount = double.tryParse(_counterOfferController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    print('[COUNTER] Sending counter-offer: \$$amount');
    ref.read(rideRequestProvider.notifier).respondToOffer(
      offerId: offerId,
      response: 'counter',
      counterAmount: amount,
    );

    _counterOfferController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Counter-offer sent!')),
    );
  }

  void _acceptOffer(String offerId) {
    print('[ACCEPT] Accepting offer: $offerId');
    ref.read(rideRequestProvider.notifier).respondToOffer(
      offerId: offerId,
      response: 'accepted',
      counterAmount: null,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Offer accepted! Ride confirmed.')),
    );

    Future.delayed(const Duration(seconds: 2), () {
      Navigator.pop(context);
    });
  }
}
