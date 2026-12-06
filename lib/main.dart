import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'models/app_user.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.init();
  Object? initError;
  try {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    initError = e;
  }
  runApp(CabShareApp(initError: initError));
}

class CabShareApp extends StatelessWidget {
  const CabShareApp({super.key, this.initError});
  final Object? initError;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance,
      builder: (_, mode, __) => MaterialApp(
        title: 'Cab Share',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: initError == null
            ? const AuthGate()
            : Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Firebase setup error:\n\n$initError',
                        textAlign: TextAlign.center),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Signed out → login. Signed in without a profile → profile setup.
/// Otherwise → home.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authChanges(),
      builder: (context, authSnap) {
        if (authSnap.connectionState == ConnectionState.waiting) {
          return const _Loading();
        }
        final user = authSnap.data;
        if (user == null) return const LoginScreen();

        return StreamBuilder<AppUser?>(
          key: ValueKey(user.uid),
          stream: FirestoreService.instance.userStream(user.uid),
          builder: (context, profileSnap) {
            if (profileSnap.hasError) {
              return Scaffold(
                  body: Center(child: Text('Error: ${profileSnap.error}')));
            }
            if (!profileSnap.hasData &&
                profileSnap.connectionState == ConnectionState.waiting) {
              return const _Loading();
            }
            final profile = profileSnap.data;
            if (profile == null || profile.phone.isEmpty) {
              return ProfileSetupScreen(firebaseUser: user, existing: profile);
            }
            return HomeScreen(user: profile);
          },
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
