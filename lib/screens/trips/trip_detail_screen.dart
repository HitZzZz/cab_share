import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/ride.dart';
import '../../models/ride_request.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common.dart';

/// Driver's view of their own trip: accept or decline seat requests.
class TripDetailScreen extends StatelessWidget {
  const TripDetailScreen({super.key, required this.rideId, required this.driver});
  final String rideId;
  final AppUser driver;

  Future<void> _confirmCancel(BuildContext context, Ride ride) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.cancel_outlined),
        title: const Text('Cancel this trip?'),
        content: const Text('Everyone who requested or booked a seat will see it as cancelled.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep trip')),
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
      await runGuarded(context, () => FirestoreService.instance.cancelRide(ride),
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
                        if (reqSnap.hasError) return Text('Error: ${reqSnap.error}');
                        if (!reqSnap.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        final reqs = reqSnap.data!
                          ..sort((a, b) => _order(a.status).compareTo(_order(b.status)));
                        if (reqs.isEmpty) {
                          return const EmptyState(
                            icon: Icons.hourglass_empty_rounded,
                            title: 'No requests yet',
                            text: 'People who want a seat will appear here.',
                          );
                        }
                        return Column(children: [
                          for (final r in reqs)
                            _RequestTile(request: r, ride: ride, driver: driver),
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

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.request, required this.ride, required this.driver});
  final RideRequest request;
  final Ride ride;
  final AppUser driver;

  @override
  Widget build(BuildContext context) {
    final db = FirestoreService.instance;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final isPending = request.status == RequestStatus.pending;
    final isAccepted = request.status == RequestStatus.accepted;
    final canAccept =
        isPending && ride.availableSeats > 0 && ride.status != RideStatus.cancelled;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Row(children: [
            UserAvatar(photoUrl: request.passengerPhoto, name: request.passengerName, radius: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(request.passengerName,
                      style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  Text(isAccepted ? request.passengerPhone : 'Wants 1 seat',
                      style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            if (isAccepted && request.passengerPhone.isNotEmpty)
              IconButton.filledTonal(
                tooltip: 'Call',
                onPressed: () => callPhone(context, request.passengerPhone),
                icon: const Icon(Icons.call_rounded),
              )
            else
              StatusChip(request.status),
          ]),
          if (isPending) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => runGuarded(context, () => db.rejectRequest(request)),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: canAccept
                      ? () => runGuarded(
                            context,
                            () => db.acceptRequest(request, driver),
                            success: 'Seat confirmed for ${request.passengerName}',
                          )
                      : null,
                  child: Text(canAccept ? 'Accept' : 'No seats left'),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}
