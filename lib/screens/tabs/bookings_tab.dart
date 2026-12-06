import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/ride_request.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common.dart';
import '../trips/ride_detail_screen.dart';

/// Seats this user has requested on other people's trips.
class BookingsTab extends StatelessWidget {
  const BookingsTab({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RideRequest>>(
      stream: FirestoreService.instance.passengerRequests(user.uid),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final now = DateTime.now();
        final upcoming =
            snap.data!.where((r) => r.departureTime.isAfter(now)).toList();
        final past = snap.data!
            .where((r) => !r.departureTime.isAfter(now))
            .toList()
          ..sort((a, b) => b.departureTime.compareTo(a.departureTime));

        if (upcoming.isEmpty && past.isEmpty) {
          return const Center(
            child: EmptyState(
              icon: Icons.confirmation_number_outlined,
              title: 'No bookings yet',
              text: 'Find a ride and request a seat. It shows up here.',
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (upcoming.isNotEmpty) ...[
              const SectionTitle('Upcoming'),
              for (final r in upcoming) _BookingCard(request: r, user: user),
            ],
            if (past.isNotEmpty) ...[
              const SectionTitle('Past'),
              for (final r in past)
                Opacity(
                    opacity: 0.65, child: _BookingCard(request: r, user: user)),
            ],
          ],
        );
      },
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.request, required this.user});
  final RideRequest request;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final showContact = request.status == RequestStatus.accepted &&
        request.departureTime.isAfter(DateTime.now());
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  RideDetailScreen(rideId: request.rideId, passenger: user),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  DateBadge(request.departureTime),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(formatTime(request.departureTime),
                            style: t.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        Text(relativeDay(request.departureTime),
                            style: t.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  StatusChip(request.status),
                ]),
                const SizedBox(height: 16),
                RouteTimeline(
                    from: request.origin, to: request.destination, dense: true),
                const SizedBox(height: 12),
                Row(children: [
                  Icon(Icons.event_seat_rounded, size: 18, color: cs.primary),
                  const SizedBox(width: 6),
                  Text(seatsLabel(request.seats),
                      style:
                          t.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text(formatFare(request.totalFare),
                      style: t.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800, color: cs.primary)),
                ]),
                if (showContact) ...[
                  const SizedBox(height: 16),
                  DriverContactCard(request: request),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
