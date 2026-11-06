import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../plans/widgets/confirm_delete_dialog.dart';
import '../../data/tables/sessions.dart' show SessionStatus;
import '../../services/workout_timer_service.dart';
import '../shared/widgets/per_second_display_ticker.dart';
import 'models/session_models.dart';
import 'providers/session_providers.dart';
import 'session_routes.dart';
import 'widgets/performed_exercise_page.dart';
import 'widgets/session_exercise_tile.dart';

/// The in-workout screen (`/session/:id`, pushed outside the shell per
/// ADR-0005), redesigned in TASK-0020 as a horizontal **pager with one page
/// per performed exercise**:
///
/// - Top: plan-name snapshot, total elapsed time (ADR-0002 rule 4) and the
///   progress indicator — resolved/total exercises plus one tappable dot per
///   exercise. The current page is tracked in [sessionCurrentPageProvider],
///   outside the widget, so it survives stream re-emissions and the display
///   ticker.
/// - Pages: inline-editable actual-value fields per set (no edit sheet),
///   countdown controls for time-based sets, and an add-set action per page.
/// - Bottom action bar: **Done** and **Skip** act on the first pending set of
///   the current page (sets are still marked done one-by-one in order within
///   an exercise; exercises in any order). Disabled when that page has no
///   pending set. While any set is pending, "End session" stays a small
///   app-bar text button; once every set is resolved the bar shows the
///   prominent **Finish** action leading to the session summary
///   (`/session/:id/summary`).
///
/// Every user action writes through to the database immediately (the
/// controller calls the repository on each mutation). Countdowns are
/// recomputed from the persisted `timer_*` timestamps every second — they
/// stay correct after app restarts, and the native foreground service's end
/// signal is only a UI-refresh hint (ADR-0003).
class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen>
    with PerSecondDisplayTicker {
  /// The native service's `timerFinished` events — a UI-refresh hint only
  /// (ADR-0003); the persisted timestamps decide what a countdown shows.
  StreamSubscription<TimerFinishedEvent>? _timerFinishedSub;

  /// Explicit exercise reorder mode (same philosophy as plan editing). While
  /// active, the pager is replaced by a drag-reorderable list.
  bool _reorderMode = false;

  bool _finishing = false;

  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    _timerFinishedSub = ref.read(sessionControllerProvider).timerEvents.listen((
      _,
    ) {
      if (mounted) setState(() {}); // UI refresh hint only.
    });
    // The foreground service runs for the session lifecycle; re-arming it on
    // (re)open covers cold-start and banner re-entry (ADR-0005).
    ref.read(sessionControllerProvider).resumeSession(widget.sessionId);
  }

  @override
  void didUpdateWidget(SessionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A different session opened in place (route parameter change): the
    // pager restarts at its first page and reorder mode ends.
    if (oldWidget.sessionId != widget.sessionId) {
      ref.read(sessionCurrentPageProvider.notifier).setPage(0);
      if (_pageController.hasClients) _pageController.jumpToPage(0);
      _reorderMode = false;
    }
  }

  @override
  void dispose() {
    _timerFinishedSub?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(sessionDetailProvider(widget.sessionId));
    final pagerState = ref.watch(sessionCurrentPageProvider);
    // Watched (not just read) so the controller — and its notification sync
    // — stays pinned while the screen is mounted: the summary screen's
    // complete/end actions must act on the same controller instance this
    // screen feeds (ADR-0004).
    final controller = ref.watch(sessionControllerProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout'),
        actions: _appBarActions(detailAsync.value),
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text('Failed to load session: $error')),
        data: (detail) {
          if (detail == null) {
            return const Center(
              child: Text('This session is no longer available.'),
            );
          }
          final running = detail.session.status == SessionStatus.running;
          final page = detail.exercises.isEmpty
              ? 0
              : pagerState.clamp(0, detail.exercises.length - 1);
          // TASK-0019: keep the foreground-service notification in sync with
          // the session state — fed on every build (the detail stream
          // re-emits on each mutation; the one-second display ticker keeps
          // the elapsed time fresh). Idempotent inside: identical content is
          // not re-pushed, so the channel is hit only on real changes and at
          // most ~1/s for the elapsed refresh.
          if (running) {
            controller.syncNotification(
              detail,
              page: page,
              nowMillis: DateTime.now().millisecondsSinceEpoch,
            );
          }
          return Column(
            children: [
              _SessionHeader(
                session: detail.session,
                exercises: detail.exercises,
                currentPage: page,
                onPageSelected: _jumpToPage,
              ),
              Expanded(
                child: _reorderMode && running
                    ? _buildReorderList(detail)
                    : _buildPager(detail.exercises, running),
              ),
              if (running && !_reorderMode) _buildBottomBar(detail, page),
            ],
          );
        },
      ),
    );
  }

  // -- app bar / header / bottom bar -----------------------------------------

  /// App bar actions of a running session: the subtle "End session" text
  /// button (the session can be ended without completing at any point) and
  /// the explicit reorder-mode toggle — the shared reorder icon per the
  /// TASK-0017 convention (TASK-0024 unification). A finished session shows
  /// no actions.
  List<Widget> _appBarActions(SessionDetailSummary? detail) {
    if (detail == null || detail.session.status != SessionStatus.running) {
      return const [];
    }
    return [
      TextButton(
        key: const Key('endSessionButton'),
        onPressed: _finishing ? null : () => _endSession(detail),
        child: const Text('End'),
      ),
      if (_reorderMode)
        IconButton(
          key: const Key('sessionReorderDone'),
          tooltip: 'Done reordering',
          icon: const Icon(Icons.check),
          onPressed: () => setState(() => _reorderMode = false),
        )
      else if (detail.exercises.length > 1)
        IconButton(
          key: const Key('sessionReorderToggle'),
          tooltip: 'Reorder exercises',
          icon: const Icon(Icons.reorder),
          onPressed: () => setState(() => _reorderMode = true),
        ),
    ];
  }

  /// The pager: one page per performed exercise in performed order. The
  /// current page lives in [sessionCurrentPageProvider] (swipes and dot taps
  /// both write through to it).
  Widget _buildPager(List<PerformedExerciseSummary> exercises, bool running) {
    if (exercises.isEmpty) {
      return const Center(child: Text('No exercises in this session.'));
    }
    return PageView.builder(
      key: const Key('sessionExercisePager'),
      controller: _pageController,
      itemCount: exercises.length,
      onPageChanged: (index) =>
          ref.read(sessionCurrentPageProvider.notifier).setPage(index),
      itemBuilder: (context, index) {
        final exercise = exercises[index];
        return PerformedExercisePage(
          key: Key('performedExercisePage-${exercise.performedExerciseId}'),
          exercise: exercise,
          nowMillis: DateTime.now().millisecondsSinceEpoch,
          enabled: running,
          onAddSet: running ? _addSet : null,
          onStartTimer: running ? _startTimer : null,
          onClearTimer: running ? _clearTimer : null,
          onUpdateSetValues: running ? _updateSetValues : null,
        );
      },
    );
  }

  /// Bottom action bar of a running session:
  /// - nothing pending anymore → the prominent **Finish** button, leading to
  ///   the session summary route (the session is completed or ended from
  ///   there; TASK-0021 implemented the summary content),
  /// - otherwise → Done/Skip acting on the current page's first pending set,
  ///   disabled when the current page has none (decided: disabled, not
  ///   hidden, so the layout stays stable and the page state stays visible).
  Widget _buildBottomBar(SessionDetailSummary detail, int page) {
    if (detail.allSetsResolved) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            key: const Key('finishSessionButton'),
            onPressed: _finishing
                ? null
                : () => _openSummary(detail.session.id),
            icon: const Icon(Icons.flag_outlined),
            label: const Text('Finish workout'),
          ),
        ),
      );
    }
    final firstPending = detail.exercises.isEmpty
        ? null
        : detail.exercises[page].firstPendingSet;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: FilledButton(
                key: const Key('bottomDoneButton'),
                onPressed: firstPending == null || _finishing
                    ? null
                    : () => _markSetDone(firstPending.id),
                child: const Text('Done'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                key: const Key('bottomSkipButton'),
                onPressed: firstPending == null || _finishing
                    ? null
                    : () => _skipSet(firstPending.id),
                child: const Text('Skip'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Explicit reorder mode: a drag-reorderable list of all performed
  /// exercises (the pager is suspended while it is active).
  Widget _buildReorderList(SessionDetailSummary detail) {
    final exercises = detail.exercises;
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: exercises.length,
      // onReorderItem never fires for custom ReorderableDragStartListener
      // handles in the leading slot (see docs/tasks/TASK-0012) — the
      // deprecated onReorder callback is the documented project workaround.
      // ignore: deprecated_member_use
      onReorder: (oldIndex, newIndex) {
        // onReorder's newIndex is the insertion slot *after* the moved item
        // when dragging down; the item is removed first, so correct it.
        if (newIndex > oldIndex) newIndex -= 1;
        final ids = exercises.map((e) => e.performedExerciseId).toList();
        final id = ids.removeAt(oldIndex);
        ids.insert(newIndex, id);
        ref
            .read(sessionControllerProvider)
            .reorderExercises(detail.session.id, ids);
      },
      itemBuilder: (context, index) {
        final exercise = exercises[index];
        return SessionExerciseTile(
          key: Key('sessionReorderItem-${exercise.performedExerciseId}'),
          exerciseName: exercise.exercise.name,
          trackingKind: exercise.exercise.trackingKind,
          setSummary: '${exercise.sets.length} set(s)',
          leading: ReorderableDragStartListener(
            key: Key('sessionReorderHandle-${exercise.performedExerciseId}'),
            index: index,
            child: const Icon(Icons.drag_handle),
          ),
        );
      },
    );
  }

  // -- intents (controller → repository → DB, ADR-0004) ----------------------

  void _jumpToPage(int index) {
    if (!_pageController.hasClients) return;
    _pageController.jumpToPage(index); // onPageChanged syncs the notifier
  }

  Future<void> _markSetDone(String setId) async {
    try {
      await ref.read(sessionControllerProvider).markSetDone(setId);
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _skipSet(String setId) =>
      ref.read(sessionControllerProvider).skipSet(setId);

  Future<void> _addSet(String performedExerciseId) =>
      ref.read(sessionControllerProvider).addSet(performedExerciseId);

  Future<void> _updateSetValues(
    String setId, {
    int? actualReps,
    int? actualDurationSeconds,
    double? actualDistance,
    double? actualWeight,
  }) {
    return ref
        .read(sessionControllerProvider)
        .updateSetValues(
          setId,
          actualReps: actualReps,
          actualDurationSeconds: actualDurationSeconds,
          actualDistance: actualDistance,
          actualWeight: actualWeight,
        );
  }

  Future<void> _startTimer(
    PerformedExerciseSummary exercise,
    PerformedSetSummary set,
  ) {
    final duration = set.plannedDurationSeconds;
    if (duration == null) return Future<void>.value();
    return ref
        .read(sessionControllerProvider)
        .startTimer(
          setId: set.id,
          label: exercise.exercise.name,
          durationSeconds: duration,
        );
  }

  Future<void> _clearTimer(String setId) =>
      ref.read(sessionControllerProvider).clearTimer(setId);

  void _openSummary(String sessionId) {
    // The session keeps running until the summary completes or ends it
    // (TASK-0021's save-to-plan toggle); back from the summary returns to
    // the workout.
    context.push(sessionSummaryPath(sessionId));
  }

  Future<void> _endSession(SessionDetailSummary detail) async {
    final confirmed = await showDeleteConfirmDialog(
      context,
      title: 'End without saving?',
      content:
          'All not-done sets are recorded as skipped and the plan is '
          'not updated.',
      confirmLabel: 'End session',
      confirmButtonKey: const Key('endSessionConfirmButton'),
    );
    if (!confirmed || !mounted) return;
    setState(() => _finishing = true);
    await ref.read(sessionControllerProvider).endSession(detail.session.id);
    if (!mounted) return;
    // Back to the plans tab; the session is finished (ADR-0005).
    context.go('/plans');
  }
}

/// Header of the in-workout screen: the plan-name snapshot and the total
/// elapsed time derived from `started_at` (ADR-0002 rule 4) — refreshed by
/// the screen's display ticker — plus the pager's progress indicator:
/// resolved/total exercises ("2/5 done") and one dot per exercise (filled
/// once the exercise is resolved, ringed on the current page; taps jump the
/// pager).
class _SessionHeader extends StatelessWidget {
  const _SessionHeader({
    required this.session,
    required this.exercises,
    required this.currentPage,
    required this.onPageSelected,
  });

  final SessionSummary session;
  final List<PerformedExerciseSummary> exercises;
  final int currentPage;
  final void Function(int page) onPageSelected;

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now().millisecondsSinceEpoch - session.startedAt;
    final resolvedCount = exercises.where((e) => e.isResolved).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  session.planName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text(
                'Elapsed ${_formatDuration(elapsed)}',
                key: const Key('sessionElapsedText'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '$resolvedCount/${exercises.length} done',
                key: const Key('sessionProgressText'),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < exercises.length; i++)
                      _ProgressDot(
                        key: Key('sessionProgressDot-$i'),
                        resolved: exercises[i].isResolved,
                        current: i == currentPage,
                        onTap: () => onPageSelected(i),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDuration(int millis) {
    final totalSeconds = millis ~/ 1000;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mmss =
        '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    return hours > 0 ? '$hours:$mmss' : mmss;
  }
}

/// One exercise dot of the progress indicator: filled when the exercise is
/// resolved, ringed while it is the pager's current page; taps jump the
/// pager to that exercise.
class _ProgressDot extends StatelessWidget {
  const _ProgressDot({
    super.key,
    required this.resolved,
    required this.current,
    required this.onTap,
  });

  final bool resolved;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: resolved ? colors.primary : colors.surfaceContainerHighest,
            border: current
                ? Border.fromBorderSide(
                    BorderSide(color: colors.primary, width: 2),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
