import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_user.dart';
import '../../services/firestore_service.dart';
import '../../widgets/common.dart';

class CreateTripScreen extends StatefulWidget {
  const CreateTripScreen({super.key, required this.driver});
  final AppUser driver;

  @override
  State<CreateTripScreen> createState() => _CreateTripScreenState();
}

class _CreateTripScreenState extends State<CreateTripScreen> {
  final _form = GlobalKey<FormState>();
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _notes = TextEditingController();
  final _fare = TextEditingController();
  int get _fareValue => int.tryParse(_fare.text.trim()) ?? 0;
  DateTime? _date;
  TimeOfDay? _time;
  int _seats = 1;
  bool _saving = false;

  DateTime? get _departure => _date == null || _time == null
      ? null
      : DateTime(
          _date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _notes.dispose();
    _fare.dispose();
    super.dispose();
  }

  void _swap() {
    final a = _from.text;
    _from.text = _to.text;
    _to.text = a;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: dateOnly(now),
      lastDate: now.add(const Duration(days: 90)),
      initialDate: _date ?? now,
      helpText: 'Trip date',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final soon = DateTime.now().add(const Duration(hours: 1));
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay(hour: soon.hour, minute: 0),
      helpText: 'Departure time',
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final departure = _departure;
    if (departure == null) {
      showMessage(context, 'Pick the trip date and departure time');
      return;
    }
    if (departure.isBefore(DateTime.now())) {
      showMessage(context, 'Departure time must be in the future');
      return;
    }
    setState(() => _saving = true);
    final ok = await runGuarded(
      context,
      () => FirestoreService.instance.createRide(
        driver: widget.driver,
        origin: _from.text.trim(),
        destination: _to.text.trim(),
        departureTime: departure,
        seats: _seats,
        farePerSeat: _fareValue,
        notes: _notes.text.trim(),
      ),
      success: 'Trip posted',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final today = dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final departure = _departure;

    return Scaffold(
      appBar: AppBar(title: const Text('Post a trip')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            const _Label('Route'),
            Row(children: [
              Expanded(
                child: Column(children: [
                  TextFormField(
                    controller: _from,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'From',
                      prefixIcon:
                          Icon(Icons.trip_origin_rounded, color: cs.primary),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _to,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'To',
                      prefixIcon:
                          Icon(Icons.location_on_rounded, color: cs.tertiary),
                    ),
                    validator: _required,
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Swap',
                onPressed: _swap,
                icon: const Icon(Icons.swap_vert_rounded),
              ),
            ]),
            const _Label('Date & time'),
            Wrap(spacing: 8, children: [
              for (final (label, day) in [
                ('Today', today),
                ('Tomorrow', tomorrow)
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _date != null && isSameDay(_date!, day),
                  onSelected: (_) => setState(() => _date = day),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _date != null && isSameDay(_date!, day)
                        ? cs.onPrimary
                        : cs.onSurface,
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: _PickerTile(
                  icon: Icons.calendar_month_rounded,
                  label: 'Date',
                  value: _date == null ? null : formatDay(_date!),
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PickerTile(
                  icon: Icons.schedule_rounded,
                  label: 'Departure time',
                  value: _time?.format(context),
                  onTap: _pickTime,
                ),
              ),
            ]),
            if (departure != null) ...[
              const SizedBox(height: 10),
              InfoMessage(
                icon: departure.isAfter(DateTime.now())
                    ? Icons.event_available_rounded
                    : Icons.warning_amber_rounded,
                color: departure.isAfter(DateTime.now()) ? null : cs.error,
                text: departure.isAfter(DateTime.now())
                    ? 'Leaves ${formatDay(departure)} at ${formatTime(departure)}'
                    : 'This time has already passed',
              ),
            ],
            const _Label('Seats to offer'),
            Row(children: [
              for (var i = 1; i <= kCarSeats; i++) ...[
                if (i > 1) const SizedBox(width: 8),
                Expanded(
                  child: _SeatOption(
                    seats: i,
                    selected: _seats == i,
                    onTap: () => setState(() => _seats = i),
                  ),
                ),
              ],
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Offering ${seatsLabel(_seats)}',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
            const _Label('Fare per seat'),
            TextFormField(
              controller: _fare,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixText: '₹ ',
                hintText: '0 for free',
                helperText: 'What each passenger pays you for one seat',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Enter a fare (0 for free)'
                  : null,
            ),
            if (_fareValue > 0) ...[
              const SizedBox(height: 10),
              InfoMessage(
                icon: Icons.payments_outlined,
                text: 'Up to ${formatFare(_fareValue * _seats)} if all '
                    '${seatsLabel(_seats)} are booked',
              ),
            ],
            const _Label('Notes (optional)'),
            TextFormField(
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Pickup point, luggage, fare share…',
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: const Icon(Icons.publish_rounded),
            label: Text(_saving ? 'Posting…' : 'Post trip'),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w800)),
      );
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final set = value != null;
    return Material(
      color: set
          ? cs.primaryContainer
          : cs.surfaceContainerHighest.withOpacity(0.55),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Icon(icon, color: set ? cs.onPrimaryContainer : cs.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: t.labelSmall?.copyWith(
                          color: set
                              ? cs.onPrimaryContainer
                              : cs.onSurfaceVariant)),
                  const SizedBox(height: 2),
                  Text(value ?? 'Select',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color:
                            set ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                      )),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _SeatOption extends StatelessWidget {
  const _SeatOption(
      {required this.seats, required this.selected, required this.onTap});
  final int seats;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fg = selected ? cs.onPrimary : cs.onSurface;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected
            ? cs.primary
            : cs.surfaceContainerHighest.withOpacity(0.55),
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(children: [
            Text('$seats',
                style: t.headlineSmall
                    ?.copyWith(color: fg, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Icon(Icons.event_seat_rounded,
                size: 18, color: selected ? fg : cs.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}
