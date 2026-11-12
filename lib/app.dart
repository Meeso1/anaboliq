import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'data/providers.dart';
import 'features/history/day_sessions_screen.dart';
import 'features/history/history_routes.dart'
    show historyDayRoute, historySessionRoute, parseHistoryDayParam;
import 'features/history/history_screen.dart';
import 'features/history/session_detail_screen.dart';
import 'features/plans/plans_screen.dart';
import 'features/session/session_routes.dart';
import 'features/session/session_screen.dart';
import 'features/session/session_start_screen.dart';
import 'features/session/session_summary_screen.dart';
import 'features/style_demo/providers/style_demo_providers.dart';
import 'features/style_demo/style_demo_routes.dart';
import 'features/style_demo/style_demo_screen.dart';
import 'features/theming/models/app_theme.dart';
import 'features/theming/providers/theme_providers.dart';
import 'features/theming/widgets/theme_switcher_button.dart';

part 'app.g.dart';

/// Paths of the two bottom-navigation tabs (ADR-0005).
const _plansPath = '/plans';
const _historyPath = '/history';

/// Root widget: `MaterialApp.router` on top of the [routerProvider]. The
/// light/dark `ThemeData` pair and the brightness mode come from the
/// [ThemeController] (persisted appearance preference, ADR-0006).
class AnaboliqApp extends ConsumerWidget {
  const AnaboliqApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themePref = ref.watch(themeControllerProvider);
    final activeTheme = resolveAppTheme(themePref.themeId);
    // Branch-only style demo (TASK-0031, feature/style-demo): while
    // enabled, the tuned demo theme overrides the persisted appearance
    // entirely (and darkTheme follows the demo brightness).
    final demoConfig = ref.watch(styleDemoControllerProvider);
    final demoActive = demoConfig.enabled;
    final demoTheme = demoActive ? demoConfig.toThemeData() : null;
    return MaterialApp.router(
      title: 'anaboliq',
      theme: demoActive ? demoTheme : activeTheme.light,
      darkTheme: demoActive ? demoTheme : activeTheme.dark,
      themeMode: demoActive
          ? (demoConfig.brightness == Brightness.dark
                ? ThemeMode.dark
                : ThemeMode.light)
          : themePref.themeMode,
      routerConfig: ref.watch(routerProvider),
    );
  }
}

/// App router: a [ShellRoute] with the two bottom-navigation tabs, Plans and
/// History (ADR-0005). The in-workout session flow is pushed outside the
/// shell: `/session/new?planId=...` (pre-start adjustments) and
/// `/session/:id` (the running/finished workout screen) — no bottom
/// navigation bar while a workout is running. The history day view
/// (`/history/day/:date`) and session detail view (`/history/session/:id`)
/// are pushed outside the shell as well (ADR-0005): no bottom navigation,
/// back returns to the history tab.
///
/// Re-entry points for a running session (ADR-0005): on cold start the
/// router redirects straight into the running session's screen, and the
/// plans home shows a "Workout in progress — Continue" banner (implemented
/// in the plans screen).
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  var coldStartChecked = false;

  final router = GoRouter(
    initialLocation: _plansPath,
    redirect: (context, state) async {
      // Cold-start redirect (ADR-0005): if a running session exists in the
      // DB when the app opens, land directly on its in-workout screen.
      // Checked once per router lifetime, only from the initial plans route.
      if (coldStartChecked || state.matchedLocation != _plansPath) {
        return null;
      }
      coldStartChecked = true;
      final running = await ref
          .read(sessionsRepositoryProvider)
          .getRunningSession();
      if (running != null) {
        return sessionPath(running.id);
      }
      return null;
    },
    routes: [
      // Session routes are pushed OUTSIDE the shell (ADR-0005): no bottom
      // navigation bar while a workout is running.
      GoRoute(
        path: sessionNewRoute,
        builder: (context, state) {
          final planId = state.uri.queryParameters['planId'];
          if (planId == null || planId.isEmpty) {
            return const _MissingPlanIdScreen();
          }
          return SessionStartScreen(planId: planId);
        },
      ),
      GoRoute(
        path: sessionIdRoute,
        builder: (context, state) =>
            SessionScreen(sessionId: state.pathParameters['id']!),
      ),
      // Post-session summary, reached via the in-workout screen's Finish
      // action (route wired in TASK-0020; content implemented in
      // TASK-0021).
      GoRoute(
        path: sessionSummaryRoute,
        builder: (context, state) =>
            SessionSummaryScreen(sessionId: state.pathParameters['id']!),
      ),
      // History day & detail views are pushed OUTSIDE the shell (ADR-0005).
      GoRoute(
        path: historyDayRoute,
        builder: (context, state) {
          final day = parseHistoryDayParam(state.pathParameters['date']!);
          if (day == null) return const _InvalidHistoryDayScreen();
          return DaySessionsScreen(day: day);
        },
      ),
      GoRoute(
        path: historySessionRoute,
        builder: (context, state) =>
            SessionDetailScreen(sessionId: state.pathParameters['id']!),
      ),
      // Temporary, branch-only style-design demo (TASK-0031,
      // feature/style-demo), pushed OUTSIDE the shell.
      GoRoute(
        path: styleDemoRoute,
        builder: (context, state) => const StyleDemoScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            _NavigationShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: _plansPath,
            builder: (context, state) => const PlansScreen(),
          ),
          GoRoute(
            path: _historyPath,
            builder: (context, state) => const HistoryScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

/// The navigation shell: tab content plus the bottom navigation bar, with
/// the temporary corner [ThemeSwitcherButton] overlaid in the bar's
/// bottom-right corner (docs/specs/app-theming.md, ADR-0006). The overlay
/// is a `Stack` sibling of the [NavigationBar] — it does not disturb the
/// tab layout and stays clear of the screens' app-bar actions.
class _NavigationShell extends ConsumerWidget {
  const _NavigationShell({required this.location, required this.child});

  /// Current shell location, used to highlight the active tab.
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Branch-only style demo (TASK-0031, feature/style-demo): the corner
    // switcher long-press opens the demo, and the demo's icon toggle swaps
    // the tab icons (and the switcher icon) to Cupertino equivalents.
    final demoConfig = ref.watch(styleDemoControllerProvider);
    final useCupertinoIcons =
        demoConfig.enabled && demoConfig.useCupertinoIcons;
    return Scaffold(
      body: child,
      bottomNavigationBar: Stack(
        children: [
          NavigationBar(
            selectedIndex: location.startsWith(_plansPath) ? 0 : 1,
            onDestinationSelected: (index) =>
                context.go(index == 0 ? _plansPath : _historyPath),
            destinations: [
              NavigationDestination(
                icon: Icon(
                  useCupertinoIcons
                      ? CupertinoIcons.bolt
                      : Icons.fitness_center_outlined,
                ),
                selectedIcon: Icon(
                  useCupertinoIcons
                      ? CupertinoIcons.bolt_fill
                      : Icons.fitness_center,
                ),
                label: 'Plans',
              ),
              NavigationDestination(
                icon: Icon(
                  useCupertinoIcons
                      ? CupertinoIcons.clock
                      : Icons.history_outlined,
                ),
                selectedIcon: Icon(
                  useCupertinoIcons
                      ? CupertinoIcons.clock_fill
                      : Icons.history,
                ),
                label: 'History',
              ),
            ],
          ),
          Positioned(
            right: 4,
            top: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              left: false,
              child: Center(
                child: ThemeSwitcherButton(
                  onLongPress: () => context.push(styleDemoRoute),
                  useCupertinoIcon: useCupertinoIcons,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Error page when `/history/day/:date` is opened with a malformed date.
class _InvalidHistoryDayScreen extends StatelessWidget {
  const _InvalidHistoryDayScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: const Center(child: Text('This day could not be shown.')),
    );
  }
}

/// Error page when `/session/new` is opened without a `planId`.
class _MissingPlanIdScreen extends StatelessWidget {
  const _MissingPlanIdScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Workout')),
      body: const Center(
        child: Text('A session can only be started from a plan.'),
      ),
    );
  }
}
