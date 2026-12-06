import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/ride_request.dart';
import '../services/ads_service.dart';
import '../services/firestore_service.dart';
import '../widgets/account_menu.dart';
import '../widgets/banner_ad_bar.dart';
import '../widgets/common.dart';
import 'profile_setup_screen.dart';
import 'tabs/bookings_tab.dart';
import 'tabs/find_rides_tab.dart';
import 'tabs/my_trips_tab.dart';
import 'tabs/requests_tab.dart';
import 'trips/create_trip_screen.dart';

/// One account, both sides: find and book rides, or post your own trips.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.user});
  final AppUser user;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _tripsTab = 3;
  int _tab = 0;

  /// Pending requests on this user's upcoming trips, for the tab badge.
  late final Stream<int> _pendingCount = FirestoreService.instance
      .driverRequests(widget.user.uid)
      .map((list) => list
          .where((r) =>
              r.status == RequestStatus.pending &&
              r.departureTime.isAfter(DateTime.now()))
          .length);

  @override
  void initState() {
    super.initState();
    // Consent prompt (where required) + Mobile Ads start, once per launch.
    AdsService.instance.init();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              gradient: brandGradient(cs),
              borderRadius: BorderRadius.circular(10),
            ),
            child:
                Icon(Icons.local_taxi_rounded, size: 20, color: cs.onPrimary),
          ),
          const SizedBox(width: 10),
          const Text('Cab Share'),
        ]),
        actions: [AccountMenu(user: widget.user), const SizedBox(width: 8)],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          FindRidesTab(user: widget.user),
          BookingsTab(user: widget.user),
          RequestsTab(user: widget.user),
          MyTripsTab(user: widget.user),
        ],
      ),
      floatingActionButton: _tab == _tripsTab
          ? FloatingActionButton.extended(
              onPressed: () => openCreateTrip(context, widget.user),
              icon: const Icon(Icons.add_road_rounded),
              label: const Text('Post a trip'),
            )
          : null,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BannerAdBar(),
          _navBar(),
        ],
      ),
    );
  }

  Widget _navBar() {
    return StreamBuilder<int>(
      stream: _pendingCount,
      builder: (context, snap) {
        final pending = snap.data ?? 0;
        Widget withBadge(IconData icon) => Badge(
              isLabelVisible: pending > 0,
              label: Text('$pending'),
              child: Icon(icon),
            );
        return NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.search_rounded),
              selectedIcon: Icon(Icons.travel_explore_rounded),
              label: 'Find rides',
            ),
            const NavigationDestination(
              icon: Icon(Icons.confirmation_number_outlined),
              selectedIcon: Icon(Icons.confirmation_number_rounded),
              label: 'Bookings',
            ),
            NavigationDestination(
              icon: withBadge(Icons.inbox_outlined),
              selectedIcon: withBadge(Icons.inbox_rounded),
              label: 'Requests',
            ),
            const NavigationDestination(
              icon: Icon(Icons.directions_car_outlined),
              selectedIcon: Icon(Icons.directions_car_rounded),
              label: 'My trips',
            ),
          ],
        );
      },
    );
  }
}

/// Opens "Post a trip". Without car details, asks for them first.
Future<void> openCreateTrip(BuildContext context, AppUser user) async {
  var driver = user;
  if (!driver.hasCar) {
    final add = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => const _AddCarSheet(),
    );
    if (add != true || !context.mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => ProfileSetupScreen(existing: driver, focusCar: true)),
    );
    if (saved != true || !context.mounted) return;
    final fresh = await FirestoreService.instance.getUser(driver.uid);
    if (fresh == null || !fresh.hasCar || !context.mounted) return;
    driver = fresh;
  }
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => CreateTripScreen(driver: driver)),
  );
}

class _AddCarSheet extends StatelessWidget {
  const _AddCarSheet();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: cs.primaryContainer, shape: BoxShape.circle),
            child: Icon(Icons.directions_car_rounded,
                size: 36, color: cs.onPrimaryContainer),
          ),
          const SizedBox(height: 16),
          Text('Driving somewhere?',
              style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Add your car model and number plate once, then post trips any time. '
            'Passengers see them only after you accept their request.',
            textAlign: TextAlign.center,
            style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add my car'),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
        ]),
      ),
    );
  }
}
