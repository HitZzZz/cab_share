import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../widgets/common.dart';

/// First-time setup and later editing. Car details are optional: add them
/// to be able to post trips; leave them empty to only book seats.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({
    super.key,
    this.firebaseUser,
    this.existing,
    this.focusCar = false,
  }) : assert(firebaseUser != null || existing != null);

  final User? firebaseUser;
  final AppUser? existing;

  /// Opened from "Post a trip" without a car: start with the car section on.
  final bool focusCar;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
      text: widget.existing?.name ?? widget.firebaseUser?.displayName ?? '');
  late final _phone = TextEditingController(
      text: widget.existing?.phone ?? widget.firebaseUser?.phoneNumber ?? '');
  late final _carModel =
      TextEditingController(text: widget.existing?.carModel ?? '');
  late final _carNumber =
      TextEditingController(text: widget.existing?.carNumber ?? '');
  late bool _drives = widget.focusCar || (widget.existing?.hasCar ?? false);
  bool _saving = false;

  /// Editing from inside the app (vs. first-time setup at the root).
  bool get _isEdit =>
      widget.existing != null && widget.existing!.phone.isNotEmpty;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _carModel.dispose();
    _carNumber.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final fb = widget.firebaseUser;
    final user = AppUser(
      uid: widget.existing?.uid ?? fb!.uid,
      name: _name.text.trim(),
      email: widget.existing?.email ?? fb?.email ?? '',
      photoUrl: widget.existing?.photoUrl ?? fb?.photoURL,
      phone: _phone.text.trim(),
      carModel: _drives ? _carModel.text.trim() : null,
      carNumber: _drives ? _carNumber.text.trim().toUpperCase() : null,
    );
    final ok = await runGuarded(
        context, () => FirestoreService.instance.saveUser(user),
        success: _isEdit ? 'Profile saved' : null);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok && Navigator.canPop(context)) Navigator.pop(context, true);
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit profile' : 'Set up your profile'),
        actions: [
          if (!_isEdit && !Navigator.canPop(context))
            IconButton(
              tooltip: 'Sign out',
              onPressed: AuthService.instance.signOut,
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (!_isEdit) ...[
              Text('Tell riders who you are',
                  style:
                      t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Your number is shared only with people you ride with.',
                  style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: 24),
            ],
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: Icon(Icons.person_outline_rounded)),
              validator: _required,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                  labelText: 'Mobile number',
                  prefixIcon: Icon(Icons.phone_outlined)),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                return digits.length < 10
                    ? 'Enter a valid mobile number'
                    : null;
              },
            ),
            const SizedBox(height: 24),
            Card(
              margin: EdgeInsets.zero,
              child: Column(children: [
                SwitchListTile(
                  value: _drives,
                  onChanged: (v) => setState(() => _drives = v),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22)),
                  secondary: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.directions_car_rounded,
                        color: cs.onPrimaryContainer),
                  ),
                  title: Text('I also drive',
                      style:
                          t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Add your car to post trips'),
                ),
                AnimatedCrossFade(
                  duration: const Duration(milliseconds: 220),
                  crossFadeState: _drives
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  firstChild: const SizedBox(width: double.infinity),
                  secondChild: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Column(children: [
                      TextFormField(
                        controller: _carModel,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                            labelText: 'Car model & colour',
                            hintText: 'e.g. Maruti Swift, white'),
                        validator: _drives ? _required : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _carNumber,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                            labelText: 'Number plate',
                            hintText: 'e.g. GJ01AB1234'),
                        validator: _drives ? _required : null,
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Icon(Icons.event_seat_rounded,
                            size: 18, color: cs.primary),
                        const SizedBox(width: 6),
                        Text('Offer up to $kCarSeats seats per trip',
                            style: t.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                      ]),
                    ]),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(
                _saving ? 'Saving…' : (_isEdit ? 'Save changes' : 'Continue')),
          ),
        ),
      ),
    );
  }
}
