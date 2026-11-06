import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../plans/widgets/confirm_delete_dialog.dart';
import '../../data/tables/performed_sets.dart';
import '../../data/tables/sessions.dart' show SessionStatus;
import '../../services/workout_timer_service.dart';
import 'models/session_models.dart';
import 'providers/session_providers.dart';
import 'widgets/performed_exercise_card.dart';
import 'widgets/performed_set_edit_sheet.dart';

/// The in-workout screen (`/session/:id`, pushed outside the shell per
/// ADR-0005): the session's performed exercises in performed order, with
/// per-set done/skip/edit actions, set additions, an explicit exercise
/// reorder mode, the live countdowns for time-based sets, and the
/// complete/end actions.
///
/// Every user action writes through to the database immediately (the
/// controller calls the repository on each mutation), and the total elapsed
/// time is derived from the session's `started_at`. Countdowns are recomputed
/// from the persisted `timer_*` timestamps every second — they stay correct
/// after app restarts, and the native foreground service's end signal is only
/// a UI-refresh hint (ADR-0003).
class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  /// One-second display ticker: keeps the elapsed time and countdowns fresh.
  /// Display only — the source of truth is the database (ADR-0003).
  Timer? _ticker;

  /// The native service's `timerFinished` events — a UI-refresh hint only
  /// (ADR-0003); the persisted timestamps decide what a countdown shows.
  StreamSubscription<TimerFinishedEvent>? _timerFinishedSub;

  /// Explicit exercise reorder mode (same philosophy as plan editing).
  bool _reorderMode = false;

  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _timerFinishedSub = ref
        .read(sessionControllerProvider)
        .timerEvents
        .listen((_) {
      if (mounted) setState(() {}); // UI refresh hint only.
    });
    // The foreground service runs for the session lifecycle; re-arming it on
    // (re)open covers cold-start and banner re-entry (ADR-0005).
    ref.read(sessionControllerProvider).resumeSession(widget.sessionId);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _timerFinishedSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(sessionDetailProvider(widget.sessionId));
    return Scaffold(
      appBar: AppBar(title: const Text('Workout')),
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
          return Column(
            children: [
              _SessionHeader(
                session: detail.session,
                reorderMode: _reorderMode,
                onReorderToggle: running && detail.exercises.length > 1
                    ? () => setState(() => _reorderMode = !_reorderMode)
                    : null,
              ),
              Expanded(
                child: _reorderMode && running
                    ? _buildReorderList(detail)
                    : _buildExerciseList(detail, running),
              ),
              if (running)
                _SessionActionBar(
                  onComplete: () => _completeSession(detail),
                  onEnd: () => _endSession(detail),
                  busy: _finishing,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildExerciseList(SessionDetailSummary detail, bool running) {
    return ListView.builder(
      key: const Key('performedExerciseList'),
      padding: const EdgeInsets.only(bottom: 8),
      itemCount: detail.exercises.length,
      itemBuilder: (context, index) {
        final exercise = detail.exercises[index];
        return PerformedExerciseCard(
          key: Key('performedExerciseCard-${exercise.performedExerciseId}'),
          exercise: exercise,
          nowMillis: DateTime.now().millisecondsSinceEpoch,
          enabled: running,
          onMarkDone: running ? _markSetDone : null,
          onSkip: running ? _skipSet : null,
          onEdit: running ? _editSet : null,
          onAddSet: running ? _addSet : null,
          onStartTimer: running ? _startTimer : null,
          onClearTimer: running ? _clearTimer : null,
        );
      },
    );
  }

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
        return ReorderableDragStartListener(
          key: Key('sessionReorderHandle-${exercise.performedExerciseId}'),
          index: index,
          child: PerformedExerciseCard(
            key: Key('performedExerciseCard-${exercise.performedExerciseId}'),
            exercise: exercise,
            nowMillis: DateTime.now().millisecondsSinceEpoch,
            enabled: false,
            leading: const Icon(Icons.drag_handle),
          ),
        );
      },
    );
  }

  // -- intents (controller → repository → DB, ADR-0004) ----------------------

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

  Future<void> _editSet(
    PerformedExerciseSummary exercise,
    PerformedSetSummary set,
  ) {
    return showPerformedSetEditor(
      context,
      set: set,
      trackingKind: exercise.exercise.trackingKind,
      onSave: ({
        actualReps,
        actualDurationSeconds,
        actualDistance,
        actualWeight,
      }) =>
          ref.read(sessionControllerProvider).updateSetValues(
                set.id,
                actualReps: actualReps,
                actualDurationSeconds: actualDurationSeconds,
                actualDistance: actualDistance,
                actualWeight: actualWeight,
              ),
    );
  }

  Future<void> _startTimer(
    PerformedExerciseSummary exercise,
    PerformedSetSummary set,
  ) {
    final duration = set.plannedDurationSeconds;
    if (duration == null) return Future<void>.value();
    return ref.read(sessionControllerProvider).startTimer(
          setId: set.id,
          label: exercise.exercise.name,
          durationSeconds: duration,
        );
  }

  Future<void> _clearTimer(String setId) =>
      ref.read(sessionControllerProvider).clearTimer(setId);

  Future<void> _completeSession(SessionDetailSummary detail) async {
    final pendingCount = detail.exercises.fold<int>(
      0,
      (count, e) => count +
          e.sets
              .where((s) => s.status == PerformedSetStatus.pending)
              .length,
    );
    final confirmed = await showDeleteConfirmDialog(
      context,
      title: 'Complete & save?',
      content: 'The session is recorded in history and the plan is updated '
          'with the performed values.'
          '${pendingCount > 0 ? '\n$pendingCount set(s) are not resolved yet.' : ''}',
      confirmLabel: 'Complete',
      confirmButtonKey: const Key('completeSessionConfirmButton'),
    );
    if (!confirmed || !mounted) return;
    setState(() => _finishing = true);
    await ref
        .read(sessionControllerProvider)
        .completeSession(detail.session.id);
    if (!mounted) return;
    // Back to the plans tab; the session is finished (ADR-0005).
    context.go('/plans');
  }

  Future<void> _endSession(SessionDetailSummary detail) async {
    final confirmed = await showDeleteConfirmDialog(
      context,
      title: 'End without saving?',
      content: 'All not-done sets are recorded as skipped and the plan is '
          'not updated.',
      confirmLabel: 'End session',
      confirmButtonKey: const Key('endSessionConfirmButton'),
    );
    if (!confirmed || !mounted) return;
    setState(() => _finishing = true);
    await ref.read(sessionControllerProvider).endSession(detail.session.id);
    if (!mounted) return;
    context.go('/plans');
  }
}

/// Header of the in-workout screen: the plan-name snapshot plus the total
/// elapsed time derived from `started_at` (ADR-0002 rule 4), refreshed by the
/// screen's display ticker.
class _SessionHeader extends StatelessWidget {
  const _SessionHeader({
    required this.session,
    required this.reorderMode,
    required this.onReorderToggle,
  });

  final SessionSummary session;
  final bool reorderMode;
  final VoidCallback? onReorderToggle;

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now().millisecondsSinceEpoch - session.startedAt;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.planName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Elapsed ${_formatDuration(elapsed)}',
                  key: const Key('sessionElapsedText'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (onReorderToggle != null)
            IconButton(
              key: Key(
                reorderMode ? 'sessionReorderDone' : 'sessionReorderToggle',
              ),
              tooltip: reorderMode ? 'Done reordering' : 'Reorder exercises',
              icon: Icon(reorderMode ? Icons.check : Icons.swap_vert),
              onPressed: onReorderToggle,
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

/// Bottom action bar of a running session: complete & save (writes performed
/// values back to the plan) or end without completing (all not-done sets
/// become skipped, plan untouched).
class _SessionActionBar extends StatelessWidget {
  const _SessionActionBar({
    required this.onComplete,
    required this.onEnd,
    required this.busy,
  });

  final VoidCallback onComplete;
  final VoidCallback onEnd;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('endSessionButton'),
                onPressed: busy ? null : onEnd,
                child: const Text('End'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                key: const Key('completeSessionButton'),
                onPressed: busy ? null : onComplete,
                icon: const Icon(Icons.check),
                label: const Text('Complete & save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
