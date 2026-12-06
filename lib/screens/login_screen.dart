import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/common.dart';
import '../widgets/google_logo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;

  Future<void> _signIn() async {
    setState(() => _busy = true);
    await runGuarded(context, () => AuthService.instance.signInWithGoogle());
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final on = cs.onPrimary;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: brandGradient(cs)),
        child: Column(
          children: [
            Expanded(
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: on.withOpacity(0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.local_taxi_rounded,
                              size: 56, color: on),
                        ),
                        const SizedBox(height: 24),
                        Text('Cab Share',
                            style: t.displaySmall?.copyWith(
                                color: on, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text('Share the ride. Split the road.',
                            style: t.titleMedium
                                ?.copyWith(color: on.withOpacity(0.85))),
                        const SizedBox(height: 32),
                        const Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            _Feature(
                                icon: Icons.add_road_rounded,
                                text: 'Post trips'),
                            _Feature(
                                icon: Icons.event_seat_rounded,
                                text: 'Book seats'),
                            _Feature(
                                icon: Icons.verified_user_rounded,
                                text: 'Contact on confirm'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(24, 28, 24, 24 + bottomInset),
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Welcome',
                      style: t.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('Sign in to find a ride or offer your free seats',
                      textAlign: TextAlign.center,
                      style:
                          t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _busy ? null : _signIn,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        backgroundColor: cs.surfaceContainerLow,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_busy)
                            const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2.5))
                          else
                            const GoogleLogo(size: 22),
                          const SizedBox(width: 12),
                          Text('Continue with Google',
                              style: t.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurface)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final on = Theme.of(context).colorScheme.onPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: on.withOpacity(0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: on),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: on, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
