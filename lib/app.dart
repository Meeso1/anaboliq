import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app.g.dart';

/// Paths of the two bottom-navigation tabs (ADR-0005).
const _plansPath = '/plans';
const _historyPath = '/history';

/// Root widget: `MaterialApp.router` on top of the [routerProvider].
class AnaboliqApp extends ConsumerWidget {
  const AnaboliqApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'anaboliq',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

/// App router: a [ShellRoute] with two bottom-navigation tabs, Plans and
/// History (ADR-0005). The in-workout session flow and session details are
/// pushed outside the shell later (TASK-0002/TASK-0003).
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final router = GoRouter(
    initialLocation: _plansPath,
    routes: [
      ShellRoute(
        builder: (context, state, child) => _NavigationShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: _plansPath,
            builder: (context, state) => const _PlansPlaceholder(),
          ),
          GoRoute(
            path: _historyPath,
            builder: (context, state) => const _HistoryPlaceholder(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

/// The navigation shell: tab content plus the bottom navigation bar.
class _NavigationShell extends StatelessWidget {
  const _NavigationShell({required this.location, required this.child});

  /// Current shell location, used to highlight the active tab.
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: location.startsWith(_plansPath) ? 0 : 1,
        onDestinationSelected: (index) =>
            context.go(index == 0 ? _plansPath : _historyPath),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center),
            label: 'Plans',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'History',
          ),
        ],
      ),
    );
  }
}

/// Temporary placeholder — the real plan screen is implemented in TASK-0001.
class _PlansPlaceholder extends StatelessWidget {
  const _PlansPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Plans')),
      body: const Center(
        child: Text('Plan screens are implemented in TASK-0001.'),
      ),
    );
  }
}

/// Temporary placeholder — the real history screens are implemented in
/// TASK-0003.
class _HistoryPlaceholder extends StatelessWidget {
  const _HistoryPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: const Center(
        child: Text('History screens are implemented in TASK-0003.'),
      ),
    );
  }
}
