import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../screens/profile_setup_screen.dart';
import '../services/ads_service.dart';
import '../services/auth_service.dart';
import '../theme/theme_controller.dart';
import 'common.dart';

/// App bar avatar: profile, theme (system / light / dark) and sign out.
class AccountMenu extends StatelessWidget {
  const AccountMenu({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Account',
      onPressed: () => showModalBottomSheet(
        context: context,
        builder: (_) => _AccountSheet(user: user),
      ),
      icon: UserAvatar(photoUrl: user.photoUrl, name: user.name, radius: 17),
    );
  }
}

class _AccountSheet extends StatelessWidget {
  const _AccountSheet({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              UserAvatar(photoUrl: user.photoUrl, name: user.name, radius: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.name,
                        style: t.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    Text(user.email,
                        style:
                            t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    if (user.hasCar) ...[
                      const SizedBox(height: 4),
                      Text('${user.carModel} • ${user.carNumber}',
                          style: t.bodySmall?.copyWith(color: cs.primary)),
                    ],
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 20),
            Text('Appearance',
                style: t.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeController.instance,
              builder: (_, mode, __) => SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto_rounded),
                      label: Text('System')),
                  ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_rounded),
                      label: Text('Light')),
                  ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_rounded),
                      label: Text('Dark')),
                ],
                selected: {mode},
                onSelectionChanged: (s) =>
                    ThemeController.instance.setMode(s.first),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline_rounded),
              title: const Text('Edit profile & car'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ProfileSetupScreen(existing: user)),
                );
              },
            ),
            ValueListenableBuilder<bool>(
              valueListenable: AdsService.instance.privacyOptionsRequired,
              builder: (_, required, __) => !required
                  ? const SizedBox.shrink()
                  : ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.privacy_tip_outlined),
                      title: const Text('Ad privacy settings'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.pop(context);
                        AdsService.instance.showPrivacyOptions();
                      },
                    ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.logout_rounded, color: cs.error),
              title: Text('Sign out', style: TextStyle(color: cs.error)),
              onTap: () {
                Navigator.pop(context);
                AuthService.instance.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}
