import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/ride.dart';
import '../../models/ride_request.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common.dart';
import '../../widgets/request_tile.dart';

/// Driver's view of their own trip: accept or decline seat requests.
class TripDetailScreen extends StatelessWidget {
  const TripDetailScreen(
      {super.key, required this.rideId, required this.driver});
  final String rideId;
  final AppUser driver;

  Future<void> _confirmCancel(BuildContext context, Ride ride) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.cancel_outlined),
        title: const Text('Cancel this trip?'),
        content: const Text(
            'Everyone who requested or booked a seat will see it as cancelled.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep trip')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel trip'),
          ),
        ],
      ),
    );
    if (yes == true && context.mounted) {
      await runGuarded(
          context, () => FirestoreService.instance.cancelRide(ride),
          success: 'Trip cancelled');
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = FirestoreService.instance;
    return StreamBuilder<Ride?>(
      stream: db.rideStream(rideId),
      builder: (context, rideSnap) {
        final ride = rideSnap.data;
        final canCancel = ride != null &&
            ride.status != RideStatus.cancelled &&
            ride.departureTime.isAfter(DateTime.now());
        return Scaffold(
          appBar: AppBar(
            title: const Text('Your trip'),
            actions: [
              if (canCancel)
                TextButton.icon(
                  onPressed: () => _confirmCancel(context, ride),
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Cancel'),
                  style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: ride == null
              ? Center(
                  child: rideSnap.hasError
                      ? Text('Error: ${rideSnap.error}')
                      : const CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    RideCard(ride: ride, showDriver: false),
                    if (ride.notes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      InfoMessage(icon: Icons.notes_rounded, text: ride.notes),
                    ],
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: SectionTitle('Seat requests'),
                    ),
                    StreamBuilder<List<RideRequest>>(
                      stream: db.requestsForRide(ride.id, driver.uid),
                      builder: (context, reqSnap) {
                        if (reqSnap.hasError) {
                          return Text('Error: ${reqSnap.error}');
                        }
                        if (!reqSnap.hasData) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        final reqs = reqSnap.data!
                          ..sort((a, b) =>
                              _order(a.status).compareTo(_order(b.status)));
                        if (reqs.isEmpty) {
                          return const EmptyState(
                            icon: Icons.hourglass_empty_rounded,
                            title: 'No requests yet',
                            text: 'People who want a seat will appear here.',
                          );
                        }
                        return Column(children: [
                          for (final r in reqs)
                            RequestTile(request: r, ride: ride, driver: driver),
                        ]);
                      },
                    ),
                  ],
                ),
        );
      },
    );
  }

  static int _order(String status) => switch (status) {
        RequestStatus.pending => 0,
        RequestStatus.accepted => 1,
        _ => 2,
      };
}
