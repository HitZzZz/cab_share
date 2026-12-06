import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/ride.dart';
import '../models/ride_request.dart';

// ------------------------------------------------------------------ helpers

String formatDay(DateTime t) => DateFormat('EEE, d MMM').format(t);
String formatTime(DateTime t) => DateFormat('h:mm a').format(t);
String formatDateTime(DateTime t) => '${formatDay(t)} • ${formatTime(t)}';

final _rupees = NumberFormat.decimalPattern('en_IN');

/// "₹1,250", or "Free" for 0.
String formatFare(int amount) =>
    amount <= 0 ? 'Free' : '₹${_rupees.format(amount)}';

/// "1 seat" / "3 seats".
String seatsLabel(int n) => n == 1 ? '1 seat' : '$n seats';

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);
bool isSameDay(DateTime a, DateTime b) => dateOnly(a) == dateOnly(b);

/// "Today", "Tomorrow", "Yesterday", or the weekday / date.
String relativeDay(DateTime t) {
  final diff = dateOnly(t).difference(dateOnly(DateTime.now())).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';
  if (diff > 1 && diff < 7) return DateFormat('EEEE').format(t);
  return DateFormat('d MMM yyyy').format(t);
}

Future<void> callPhone(BuildContext context, String phone) async {
  final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
  if (!ok && context.mounted) showMessage(context, 'Could not open the dialer');
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Runs [action], showing any error as a snackbar.
Future<bool> runGuarded(BuildContext context, Future<void> Function() action,
    {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) showMessage(context, success);
    return true;
  } catch (e) {
    if (context.mounted) {
      showMessage(context, e.toString().replaceFirst('Exception: ', ''));
    }
    return false;
  }
}

LinearGradient brandGradient(ColorScheme cs) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [cs.primary, Color.lerp(cs.primary, cs.tertiary, 0.75)!],
    );

// ------------------------------------------------------------------ widgets

class UserAvatar extends StatelessWidget {
  const UserAvatar(
      {super.key, this.photoUrl, required this.name, this.radius = 20});
  final String? photoUrl;
  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    return CircleAvatar(
      radius: radius,
      backgroundColor: cs.secondaryContainer,
      foregroundColor: cs.onSecondaryContainer,
      backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
      child: hasPhoto
          ? null
          : Text(name.isEmpty ? '?' : name[0].toUpperCase(),
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: radius * 0.8)),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, base) = switch (status) {
      RideStatus.open => ('Open', const Color(0xFF16A34A)),
      RideStatus.full => ('Full', const Color(0xFFEA580C)),
      RideStatus.cancelled => ('Cancelled', const Color(0xFF64748B)),
      RequestStatus.pending => ('Pending', const Color(0xFF2563EB)),
      RequestStatus.accepted => ('Confirmed', const Color(0xFF16A34A)),
      RequestStatus.rejected => ('Declined', const Color(0xFFDC2626)),
      _ => (status, const Color(0xFF64748B)),
    };
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? Color.lerp(base, Colors.white, 0.35)! : base;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: base.withOpacity(dark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                color: fg, fontWeight: FontWeight.w700, fontSize: 12)),
      ]),
    );
  }
}

/// Calendar-style badge: month / day / weekday.
class DateBadge extends StatelessWidget {
  const DateBadge(this.date, {super.key, this.size = 56});
  final DateTime date;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final color = cs.onPrimaryContainer;
    return Container(
      width: size,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(DateFormat('MMM').format(date).toUpperCase(),
            style: t.labelSmall?.copyWith(
                color: color, fontWeight: FontWeight.w800, letterSpacing: 1)),
        Text('${date.day}',
            style: t.headlineSmall?.copyWith(
                color: color, fontWeight: FontWeight.w800, height: 1.1)),
        Text(DateFormat('EEE').format(date),
            style: t.labelSmall?.copyWith(color: color.withOpacity(0.8))),
      ]),
    );
  }
}

/// Vertical "from → to" timeline.
class RouteTimeline extends StatelessWidget {
  const RouteTimeline(
      {super.key, required this.from, required this.to, this.dense = false});
  final String from;
  final String to;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final place = (dense ? t.titleSmall : t.titleMedium)
        ?.copyWith(fontWeight: FontWeight.w700);
    final label = t.labelSmall?.copyWith(
        color: cs.onSurfaceVariant,
        letterSpacing: 1,
        fontWeight: FontWeight.w600);

    Widget dot(Color c, {bool hollow = false}) => Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: hollow ? Colors.transparent : c,
            border: Border.all(color: c, width: 3),
          ),
        );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 14,
            child: Column(children: [
              const SizedBox(height: 22),
              dot(cs.primary, hollow: true),
              Expanded(
                child: Container(
                  width: 2,
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  color: cs.outlineVariant,
                ),
              ),
              dot(cs.tertiary),
              const SizedBox(height: 6),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FROM', style: label),
                Text(from,
                    style: place, maxLines: 1, overflow: TextOverflow.ellipsis),
                SizedBox(height: dense ? 8 : 12),
                Text('TO', style: label),
                Text(to,
                    style: place, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SeatsIndicator extends StatelessWidget {
  const SeatsIndicator(
      {super.key, required this.available, required this.total});
  final int available;
  final int total;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < total; i++)
        Icon(
          i < available ? Icons.event_seat : Icons.event_seat_outlined,
          size: 18,
          color: i < available ? cs.primary : cs.outline,
        ),
      const SizedBox(width: 6),
      Text(available == 0 ? 'Full' : '$available left',
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(fontWeight: FontWeight.w700)),
    ]);
  }
}

class RideCard extends StatelessWidget {
  const RideCard(
      {super.key, required this.ride, this.onTap, this.showDriver = true});
  final Ride ride;
  final VoidCallback? onTap;
  final bool showDriver;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final booked = ride.totalSeats - ride.availableSeats;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                DateBadge(ride.departureTime),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formatTime(ride.departureTime),
                          style: t.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      Text(relativeDay(ride.departureTime),
                          style: t.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  StatusChip(ride.status),
                  const SizedBox(height: 6),
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: formatFare(ride.farePerSeat),
                        style: t.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800, color: cs.primary)),
                    if (ride.farePerSeat > 0)
                      TextSpan(
                          text: ' /seat',
                          style: t.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant)),
                  ])),
                ]),
              ]),
              const SizedBox(height: 16),
              RouteTimeline(from: ride.origin, to: ride.destination),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 12),
              Row(children: [
                if (showDriver) ...[
                  UserAvatar(
                      photoUrl: ride.driverPhoto,
                      name: ride.driverName,
                      radius: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ride.driverName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        Text(ride.carModel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ] else
                  Expanded(
                    child: Text('$booked of ${ride.totalSeats} booked',
                        style:
                            t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  ),
                SeatsIndicator(
                    available: ride.availableSeats, total: ride.totalSeats),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// A white number plate.
class NumberPlate extends StatelessWidget {
  const NumberPlate(this.number, {super.key});
  final String number;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.black87, width: 2),
        ),
        child: Text(number,
            style: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                fontFamily: 'monospace')),
      );
}

/// Driver details a passenger sees once their request is accepted.
class DriverContactCard extends StatelessWidget {
  const DriverContactCard({super.key, required this.request});
  final RideRequest request;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final on = cs.onPrimary;
    final name = request.driverName ?? '-';
    final phone = request.driverPhone ?? '';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: brandGradient(cs),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.verified_rounded, color: on, size: 18),
            const SizedBox(width: 6),
            Text('Seat confirmed • Your driver',
                style: t.labelLarge
                    ?.copyWith(color: on, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: on.withOpacity(0.2),
              child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                  style: TextStyle(
                      color: on, fontWeight: FontWeight.w800, fontSize: 20)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: t.titleMedium
                          ?.copyWith(color: on, fontWeight: FontWeight.w800)),
                  Text(request.carModel ?? '',
                      style:
                          t.bodyMedium?.copyWith(color: on.withOpacity(0.85))),
                ],
              ),
            ),
            if ((request.carNumber ?? '').isNotEmpty)
              NumberPlate(request.carNumber!),
          ]),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            decoration: BoxDecoration(
              color: on.withOpacity(0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(children: [
              Icon(Icons.phone_rounded, color: on, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(phone.isEmpty ? '-' : phone,
                    style: t.titleMedium
                        ?.copyWith(color: on, fontWeight: FontWeight.w700)),
              ),
              if (phone.isNotEmpty)
                FilledButton.icon(
                  onPressed: () => callPhone(context, phone),
                  style: FilledButton.styleFrom(
                    backgroundColor: on,
                    foregroundColor: cs.primary,
                    minimumSize: const Size(0, 40),
                  ),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: const Text('Call'),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Gradient greeting banner at the top of a tab.
class HeroHeader extends StatelessWidget {
  const HeroHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.child,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      decoration: BoxDecoration(
        gradient: brandGradient(cs),
        borderRadius: BorderRadius.circular(28),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned(
          right: -18,
          top: -14,
          child: Icon(icon, size: 120, color: cs.onPrimary.withOpacity(0.12)),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: t.headlineSmall?.copyWith(
                      color: cs.onPrimary, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: t.bodyMedium
                      ?.copyWith(color: cs.onPrimary.withOpacity(0.85))),
              if (child != null) ...[const SizedBox(height: 16), child!],
            ],
          ),
        ),
      ]),
    );
  }
}

/// Small translucent stat box for [HeroHeader].
class StatPill extends StatelessWidget {
  const StatPill({super.key, required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.onPrimary.withOpacity(0.15),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value,
            style: t.titleLarge
                ?.copyWith(color: cs.onPrimary, fontWeight: FontWeight.w800)),
        Text(label,
            style:
                t.labelSmall?.copyWith(color: cs.onPrimary.withOpacity(0.85))),
      ]),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.icon, required this.title, this.text});
  final IconData icon;
  final String title;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
              color: cs.surfaceContainerHighest, shape: BoxShape.circle),
          child: Icon(icon, size: 36, color: cs.primary),
        ),
        const SizedBox(height: 16),
        Text(title,
            textAlign: TextAlign.center,
            style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        if (text != null) ...[
          const SizedBox(height: 6),
          Text(text!,
              textAlign: TextAlign.center,
              style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        ],
      ]),
    );
  }
}

/// Icon + caption + value inside a tinted box.
class InfoMessage extends StatelessWidget {
  const InfoMessage(
      {super.key, required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = color ?? cs.primary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(children: [
        Icon(icon, color: c),
        const SizedBox(width: 12),
        Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
      ]),
    );
  }
}
