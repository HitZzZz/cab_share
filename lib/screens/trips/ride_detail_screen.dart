import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/ride.dart';
import '../../models/ride_request.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common.dart';

/// Passenger's view of someone else's trip: request a seat, then — once
/// accepted — see the driver's phone, car and number plate.
class RideDetailScreen extends StatelessWidget {
  const RideDetailScreen(
      {super.key, required this.rideId, required this.passenger});
  final String rideId;
  final AppUser passenger;

  @override
  Widget build(BuildContext context) {
    final db = FirestoreService.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Ride details')),
      body: StreamBuilder<Ride?>(
        stream: db.rideStream(rideId),
        builder: (context, rideSnap) {
          if (rideSnap.hasError) {
            return Center(child: Text('Error: ${rideSnap.error}'));
          }
          if (!rideSnap.hasData) {
            return rideSnap.connectionState == ConnectionState.waiting
                ? const Center(child: CircularProgressIndicator())
                : const EmptyState(
                    icon: Icons.error_outline, title: 'Ride not found');
          }
          final ride = rideSnap.data!;
          return StreamBuilder<RideRequest?>(
            stream: db.passengerRequestForRide(ride.id, passenger.uid),
            builder: (context, reqSnap) {
              if (reqSnap.hasError) {
                return Center(child: Text('Error: ${reqSnap.error}'));
              }
              final loading = !reqSnap.hasData &&
                  reqSnap.connectionState == ConnectionState.waiting;
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  RideCard(ride: ride),
                  if (ride.notes.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    InfoMessage(icon: Icons.notes_rounded, text: ride.notes),
                  ],
                  const SizedBox(height: 16),
                  if (loading)
                    const Center(child: CircularProgressIndicator())
                  else
                    _Action(
                        ride: ride,
                        request: reqSnap.data,
                        passenger: passenger),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _Action extends StatefulWidget {
  const _Action(
      {required this.ride, required this.request, required this.passenger});
  final Ride ride;
  final RideRequest? request;
  final AppUser passenger;

  @override
  State<_Action> createState() => _ActionState();
}

class _ActionState extends State<_Action> {
  bool _busy = false;
  int _seats = 1;

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    await runGuarded(context, action, success: success);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final db = FirestoreService.instance;
    final req = widget.request;
    final ride = widget.ride;

    if (ride.driverId == widget.passenger.uid) {
      return const InfoMessage(
          icon: Icons.directions_car_rounded,
          text: 'This is your own trip. Manage it from "My trips".');
    }

    if (req == null) {
      if (!ride.isBookable) {
        return InfoMessage(
          icon: Icons.block_rounded,
          color: cs.error,
          text: ride.status == RideStatus.cancelled
              ? 'This trip was cancelled by the driver.'
              : 'This trip is no longer taking requests.',
        );
      }
      // Seats left can drop while the screen is open.
      final seats = _seats.clamp(1, ride.availableSeats);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SeatPicker(
            seats: seats,
            max: ride.availableSeats,
            farePerSeat: ride.farePerSeat,
            onChanged: (n) => setState(() => _seats = n),
          ),
          const SizedBox(height: 12),
          const InfoMessage(
            icon: Icons.lock_outline_rounded,
            text: "The driver's mobile number and number plate are shown once "
                'they accept your request.',
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _run(
                    () => db.requestSeats(ride, widget.passenger, seats),
                    'Request for ${seatsLabel(seats)} sent to ${ride.driverName}'),
            icon: const Icon(Icons.event_seat_rounded),
            label: Text('Request ${seatsLabel(seats)}'
                '${ride.farePerSeat > 0 ? ' • ${formatFare(seats * ride.farePerSeat)}' : ''}'),
          ),
        ],
      );
    }

    return switch (req.status) {
      RequestStatus.accepted => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BookingSummary(request: req),
            const SizedBox(height: 12),
            DriverContactCard(request: req),
          ],
        ),
      RequestStatus.pending => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BookingSummary(request: req),
            const SizedBox(height: 12),
            const InfoMessage(
              icon: Icons.hourglass_top_rounded,
              text: 'Request sent. Waiting for the driver to accept.',
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () =>
                      _run(() => db.withdrawRequest(req), 'Request withdrawn'),
              child: const Text('Withdraw request'),
            ),
          ],
        ),
      RequestStatus.rejected => InfoMessage(
          icon: Icons.close_rounded,
          color: cs.error,
          text: 'The driver declined this request.'),
      _ => InfoMessage(
          icon: Icons.block_rounded,
          color: cs.error,
          text: 'This trip was cancelled by the driver.'),
    };
  }
}

/// "How many seats?" with − / + and the total fare.
class _SeatPicker extends StatelessWidget {
  const _SeatPicker({
    required this.seats,
    required this.max,
    required this.farePerSeat,
    required this.onChanged,
  });
  final int seats;
  final int max;
  final int farePerSeat;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How many seats?',
                      style:
                          t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  Text('${seatsLabel(max)} left',
                      style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Fewer seats',
              onPressed: seats > 1 ? () => onChanged(seats - 1) : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            SizedBox(
              width: 44,
              child: Text('$seats',
                  textAlign: TextAlign.center,
                  style:
                      t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            ),
            IconButton.filledTonal(
              tooltip: 'More seats',
              onPressed: seats < max ? () => onChanged(seats + 1) : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ]),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < max; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Icon(
                    i < seats
                        ? Icons.event_seat_rounded
                        : Icons.event_seat_outlined,
                    color: i < seats ? cs.primary : cs.outline,
                  ),
                ),
            ],
          ),
          if (farePerSeat > 0) ...[
            const Divider(height: 28),
            Row(children: [
              Text('${formatFare(farePerSeat)} × $seats',
                  style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              const Spacer(),
              Text('Total ${formatFare(farePerSeat * seats)}',
                  style: t.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800, color: cs.primary)),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// What the passenger asked for: seats and total fare.
class _BookingSummary extends StatelessWidget {
  const _BookingSummary({required this.request});
  final RideRequest request;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(Icons.event_seat_rounded, color: cs.primary),
        title: Text('Your booking: ${seatsLabel(request.seats)}',
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: request.farePerSeat > 0
            ? Text('${formatFare(request.farePerSeat)} × ${request.seats}')
            : null,
        trailing: Text(formatFare(request.totalFare),
            style: t.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800, color: cs.primary)),
      ),
    );
  }
}
