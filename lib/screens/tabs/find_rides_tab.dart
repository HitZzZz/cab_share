import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/app_user.dart';
import '../../models/ride.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common.dart';
import '../trips/ride_detail_screen.dart';

class FindRidesTab extends StatefulWidget {
  const FindRidesTab({super.key, required this.user});
  final AppUser user;

  @override
  State<FindRidesTab> createState() => _FindRidesTabState();
}

class _FindRidesTabState extends State<FindRidesTab> {
  final _search = TextEditingController();
  late final Stream<List<Ride>> _rides = FirestoreService.instance.openRides();
  DateTime? _day; // null = any day

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: dateOnly(now),
      lastDate: now.add(const Duration(days: 90)),
      initialDate: _day ?? now,
      helpText: 'Travel date',
    );
    if (picked != null) setState(() => _day = picked);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return StreamBuilder<List<Ride>>(
      stream: _rides,
      builder: (context, snap) {
        final q = _search.text.trim().toLowerCase();
        final rides = (snap.data ?? [])
            .where((r) => r.driverId != widget.user.uid && r.availableSeats > 0)
            .where((r) => _day == null || isSameDay(r.departureTime, _day!))
            .where((r) =>
                q.isEmpty ||
                r.origin.toLowerCase().contains(q) ||
                r.destination.toLowerCase().contains(q))
            .toList();

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            HeroHeader(
              title: 'Hi, ${widget.user.firstName}',
              subtitle: 'Where are you heading?',
              icon: Icons.near_me_rounded,
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  fillColor: cs.surface,
                  hintText: 'Search a place (from or to)',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            _dateChips(cs),
            SectionTitle(
              _day == null ? 'Upcoming rides' : 'Rides on ${formatDay(_day!)}',
              trailing: snap.hasData
                  ? Text('${rides.length} found',
                      style: TextStyle(color: cs.onSurfaceVariant))
                  : null,
            ),
            if (snap.hasError)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Error: ${snap.error}'),
              )
            else if (!snap.hasData)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (rides.isEmpty)
              const EmptyState(
                icon: Icons.no_crash_rounded,
                title: 'No rides found',
                text: 'Try another date or place, or check back later.',
              )
            else
              for (final r in rides)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: RideCard(
                    ride: r,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RideDetailScreen(
                            rideId: r.id, passenger: widget.user),
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  Widget _dateChips(ColorScheme cs) {
    final today = dateOnly(DateTime.now());
    final days = List.generate(7, (i) => today.add(Duration(days: i)));
    final customDay = _day != null && !days.any((d) => isSameDay(d, _day!));

    Widget chip(String label, bool selected, VoidCallback onTap,
            {IconData? icon}) =>
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label),
            avatar: icon == null
                ? null
                : Icon(icon,
                    size: 16, color: selected ? cs.onPrimary : cs.primary),
            selected: selected,
            onSelected: (_) => onTap(),
            labelStyle: TextStyle(
              color: selected ? cs.onPrimary : cs.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        );

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        children: [
          chip('Any day', _day == null, () => setState(() => _day = null)),
          for (var i = 0; i < days.length; i++)
            chip(
              i == 0
                  ? 'Today'
                  : i == 1
                      ? 'Tomorrow'
                      : DateFormat('EEE d').format(days[i]),
              _day != null && isSameDay(days[i], _day!),
              () => setState(() => _day = days[i]),
            ),
          chip(
            customDay ? DateFormat('d MMM').format(_day!) : 'Pick date',
            customDay,
            _pickDate,
            icon: Icons.calendar_month_rounded,
          ),
        ],
      ),
    );
  }
}
