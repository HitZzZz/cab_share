import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/ride_request.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common.dart';
import '../../widgets/request_tile.dart';
import '../home_screen.dart';
import '../trips/trip_detail_screen.dart';

/// Driver inbox: seat requests across all of this user's upcoming trips.
class RequestsTab extends StatelessWidget {
  const RequestsTab({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return StreamBuilder<List<RideRequest>>(
      stream: FirestoreService.instance.driverRequests(user.uid),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final now = DateTime.now();
        final upcoming =
            snap.data!.where((r) => r.departureTime.isAfter(now)).toList();
        final pending =
            upcoming.where((r) => r.status == RequestStatus.pending).toList();
        final confirmed =
            upcoming.where((r) => r.status == RequestStatus.accepted).toList();
        final seats = confirmed.fold<int>(0, (s, r) => s + r.seats);
        final earnings = confirmed.fold<int>(0, (s, r) => s + r.totalFare);

        void openTrip(RideRequest r) => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    TripDetailScreen(rideId: r.rideId, driver: user),
              ),
            );

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            HeroHeader(
              title: 'Seat requests',
              subtitle: pending.isEmpty
                  ? 'You are all caught up.'
                  : '${pending.length} waiting for your answer',
              icon: Icons.notifications_active_rounded,
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                StatPill(value: '${pending.length}', label: 'Waiting'),
                StatPill(value: '$seats', label: 'Seats confirmed'),
                StatPill(value: formatFare(earnings), label: 'Expected'),
              ]),
            ),
            if (pending.isEmpty && confirmed.isEmpty)
              EmptyState(
                icon: Icons.inbox_rounded,
                title: 'No requests yet',
                text: user.hasCar
                    ? 'When someone asks for seats on your trips, it shows up here.'
                    : 'Post a trip and requests from passengers show up here.',
              ),
            if (pending.isEmpty && confirmed.isEmpty && !user.hasCar)
              Center(
                child: FilledButton.tonalIcon(
                  onPressed: () => openCreateTrip(context, user),
                  icon: const Icon(Icons.add_road_rounded),
                  label: const Text('Post a trip'),
                ),
              ),
            if (pending.isNotEmpty) ...[
              SectionTitle('Waiting for you',
                  trailing: _CountBadge(pending.length, color: cs.error)),
              for (final r in pending)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: RequestTile(
                    request: r,
                    driver: user,
                    showTrip: true,
                    onOpenTrip: () => openTrip(r),
                  ),
                ),
            ],
            if (confirmed.isNotEmpty) ...[
              const SectionTitle('Confirmed passengers'),
              for (final r in confirmed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: RequestTile(
                    request: r,
                    driver: user,
                    showTrip: true,
                    onOpenTrip: () => openTrip(r),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count, {required this.color});
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(12)),
        child: Text('$count',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800)),
      );
}
