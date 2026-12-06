import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/ride.dart';
import '../models/ride_request.dart';
import '../services/firestore_service.dart';
import 'common.dart';

/// One seat request, as the driver sees it: who, how many seats, the fare,
/// and Accept / Decline while pending.
///
/// Pass [ride] when it is already loaded (trip screen); otherwise the tile
/// listens to the ride itself to know how many seats are left. [showTrip]
/// adds the trip's date, time and route on top (Requests tab).
class RequestTile extends StatelessWidget {
  const RequestTile({
    super.key,
    required this.request,
    required this.driver,
    this.ride,
    this.showTrip = false,
    this.onOpenTrip,
  });

  final RideRequest request;
  final AppUser driver;
  final Ride? ride;
  final bool showTrip;
  final VoidCallback? onOpenTrip;

  @override
  Widget build(BuildContext context) {
    if (ride != null) return _build(context, ride);
    return StreamBuilder<Ride?>(
      stream: FirestoreService.instance.rideStream(request.rideId),
      builder: (context, snap) => _build(context, snap.data),
    );
  }

  Widget _build(BuildContext context, Ride? ride) {
    final db = FirestoreService.instance;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final isPending = request.status == RequestStatus.pending;
    final isAccepted = request.status == RequestStatus.accepted;
    final seatsLeft = ride?.availableSeats ?? 0;
    final rideOpen = ride != null && ride.status != RideStatus.cancelled;
    final canAccept = isPending && rideOpen && seatsLeft >= request.seats;

    String acceptLabel() {
      if (ride == null) return 'Accept';
      if (!rideOpen) return 'Trip cancelled';
      if (seatsLeft == 0) return 'No seats left';
      if (seatsLeft < request.seats) {
        return 'Only ${seatsLabel(seatsLeft)} left';
      }
      return 'Accept';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        if (showTrip)
          InkWell(
            onTap: onOpenTrip,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              color: cs.surfaceContainerHigh,
              child: Row(children: [
                DateBadge(request.departureTime, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${formatTime(request.departureTime)} • '
                          '${relativeDay(request.departureTime)}',
                          style: t.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text('${request.origin} → ${request.destination}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant)),
                      if (ride != null)
                        Text(
                            '${seatsLabel(seatsLeft)} left of ${ride.totalSeats}',
                            style: t.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (onOpenTrip != null)
                  Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ]),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            Row(children: [
              UserAvatar(
                  photoUrl: request.passengerPhoto,
                  name: request.passengerName,
                  radius: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(request.passengerName,
                        style: t.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    Text(
                      isAccepted && request.passengerPhone.isNotEmpty
                          ? request.passengerPhone
                          : 'Wants ${seatsLabel(request.seats)}',
                      style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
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
            const SizedBox(height: 10),
            Row(children: [
              for (var i = 0; i < request.seats; i++)
                Icon(Icons.event_seat_rounded, size: 18, color: cs.primary),
              const SizedBox(width: 6),
              Text(seatsLabel(request.seats),
                  style: t.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              const Spacer(),
              if (request.farePerSeat > 0)
                Text('${formatFare(request.farePerSeat)} × ${request.seats} = ',
                    style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              Text(formatFare(request.totalFare),
                  style: t.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800, color: cs.primary)),
            ]),
            if (isPending) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44)),
                    onPressed: () =>
                        runGuarded(context, () => db.rejectRequest(request)),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: canAccept
                        ? () => runGuarded(
                              context,
                              () => db.acceptRequest(request, driver),
                              success:
                                  '${seatsLabel(request.seats)} confirmed for '
                                  '${request.passengerName}',
                            )
                        : null,
                    child: Text(acceptLabel()),
                  ),
                ),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}
