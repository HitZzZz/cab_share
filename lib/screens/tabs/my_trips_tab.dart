import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/ride.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common.dart';
import '../home_screen.dart';
import '../trips/trip_detail_screen.dart';

/// Trips this user posted as the driver.
class MyTripsTab extends StatelessWidget {
  const MyTripsTab({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return StreamBuilder<List<Ride>>(
      stream: FirestoreService.instance.driverRides(user.uid),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final now = DateTime.now();
        final rides = snap.data!;
        final upcoming = rides
            .where((r) =>
                r.status != RideStatus.cancelled &&
                r.departureTime.isAfter(now))
            .toList()
          ..sort((a, b) => a.departureTime.compareTo(b.departureTime));
        final past = rides.where((r) => !upcoming.contains(r)).toList();
        final booked = upcoming.fold<int>(
            0, (sum, r) => sum + r.totalSeats - r.availableSeats);

        return ListView(
          padding: const EdgeInsets.only(bottom: 100),
          children: [
            HeroHeader(
              title: 'Your trips',
              subtitle: user.hasCar
                  ? '${user.carModel} • ${user.carNumber}'
                  : 'Driving somewhere? Add your car and offer your free seats.',
              icon: Icons.directions_car_rounded,
              child: user.hasCar
                  ? Row(children: [
                      StatPill(value: '${upcoming.length}', label: 'Upcoming'),
                      const SizedBox(width: 10),
                      StatPill(value: '$booked', label: 'Seats booked'),
                    ])
                  : FilledButton.icon(
                      onPressed: () => openCreateTrip(context, user),
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.onPrimary,
                        foregroundColor: cs.primary,
                        minimumSize: const Size(0, 44),
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add my car'),
                    ),
            ),
            if (rides.isEmpty)
              const EmptyState(
                icon: Icons.add_road_rounded,
                title: 'No trips posted',
                text: 'Tap "Post a trip" to share your route, date and time.',
              ),
            if (upcoming.isNotEmpty) ...[
              const SectionTitle('Upcoming'),
              for (final r in upcoming) _tripCard(context, r),
            ],
            if (past.isNotEmpty) ...[
              const SectionTitle('Past & cancelled'),
              for (final r in past)
                Opacity(opacity: 0.65, child: _tripCard(context, r)),
            ],
          ],
        );
      },
    );
  }

  Widget _tripCard(BuildContext context, Ride ride) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: RideCard(
          ride: ride,
          showDriver: false,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TripDetailScreen(rideId: ride.id, driver: user),
            ),
          ),
        ),
      );
}
