import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/ride.dart';
import '../../models/ride_request.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common.dart';

/// Passenger's view of someone else's trip: request a seat, then — once
/// accepted — see the driver's phone, car and number plate.
class RideDetailScreen extends StatelessWidget {
  const RideDetailScreen({super.key, required this.rideId, required this.passenger});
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
          if (rideSnap.hasError) return Center(child: Text('Error: ${rideSnap.error}'));
          if (!rideSnap.hasData) {
            return rideSnap.connectionState == ConnectionState.waiting
                ? const Center(child: CircularProgressIndicator())
                : const EmptyState(icon: Icons.error_outline, title: 'Ride not found');
          }
          final ride = rideSnap.data!;
          return StreamBuilder<RideRequest?>(
            stream: db.passengerRequestForRide(ride.id, passenger.uid),
            builder: (context, reqSnap) {
              if (reqSnap.hasError) return Center(child: Text('Error: ${reqSnap.error}'));
              final loading =
                  !reqSnap.hasData && reqSnap.connectionState == ConnectionState.waiting;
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
                    _Action(ride: ride, request: reqSnap.data, passenger: passenger),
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
  const _Action({required this.ride, required this.request, required this.passenger});
  final Ride ride;
  final RideRequest? request;
  final AppUser passenger;

  @override
  State<_Action> createState() => _ActionState();
}

class _ActionState extends State<_Action> {
  bool _busy = false;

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
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InfoMessage(
            icon: Icons.lock_outline_rounded,
            text: "The driver's mobile number and number plate are shown once "
                'they accept your request.',
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _run(() => db.requestSeat(ride, widget.passenger),
                    'Request sent to ${ride.driverName}'),
            icon: const Icon(Icons.event_seat_rounded),
            label: const Text('Request a seat'),
          ),
        ],
      );
    }

    return switch (req.status) {
      RequestStatus.accepted => DriverContactCard(request: req),
      RequestStatus.pending => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const InfoMessage(
              icon: Icons.hourglass_top_rounded,
              text: 'Request sent. Waiting for the driver to accept.',
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _run(() => db.withdrawRequest(req), 'Request withdrawn'),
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
