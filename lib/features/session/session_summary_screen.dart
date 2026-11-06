import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/tables/performed_sets.dart' show PerformedSetStatus;
import '../../data/tables/sessions.dart' show SessionStatus;
import '../shared/widgets/performed_set_label.dart';
import 'models/session_models.dart';
import 'providers/session_providers.dart';

/// The post-session summary route (`/session/:id/summary`), reached via the
/// in-workout screen's prominent **Finish** action once no set is pending
/// anymore (TASK-0020 wired the route; TASK-0021 implements the content and
/// the complete-vs-end decision).
///
/// The session is still running here — it only becomes completed/ended when
/// the bottom action is pressed, so back navigation returns to the workout.
///
/// Content (default decisions recorded in docs/tasks/TASK-0021): the
/// plan-name snapshot, "Workout finished", the total elapsed time
/// (ADR-0002 rule 4, derived statically at render — no display ticker), the
/// counts (exercises done/total, sets done/skipped/total) and one read-only
/// card per performed exercise with its sets rendered through the shared
/// performed-set widget (TASK-0013), like the history detail view.
///
/// Bottom action: the **"Save changes to plan"** switch directly above the
/// finish button. ON (default) completes the session **with save-back** to
/// the plan (performed-only updates, added sets persisted, skipped sets left
/// in the plan); OFF ends it without saving (not-done work recorded as
/// skipped, plan untouched) — both transitions live in the repository and
/// are invoked through [SessionController] (ADR-0004). Either way the
/// foreground service stops and the app leaves the session flow for
/// `/history`, where the finished session shows with its final status.
class SessionSummaryScreen extends ConsumerStatefulWidget {
  const SessionSummaryScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<SessionSummaryScreen> createState() =>
      _SessionSummaryScreenState();
}

class _SessionSummaryScreenState extends ConsumerState<SessionSummaryScreen> {
  /// Default ON: with nothing left pending, saving the performed values back
  /// to the plan is the normal path — turning the switch off is the explicit
  /// "don't touch my plan" choice (recorded in docs/tasks/TASK-0021).
  bool _saveToPlan = true;

  /// True while the complete/end transition runs; the bottom action disables
  /// itself so the session cannot be finished twice.
  bool _finishing = false;

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(sessionDetailProvider(widget.sessionId));
    return Scaffold(
      key: const Key('sessionSummaryScreen'),
      appBar: AppBar(title: const Text('Workout summary')),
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
          return _SummaryList(detail: detail);
        },
      ),
      bottomNavigationBar: _finishAction(detailAsync.value),
    );
  }

  /// The "Save changes to plan" switch directly above the finish button —
  /// the summary's whole purpose. Only shown while the session is still
  /// running: a session that was completed/ended elsewhere meanwhile (e.g.
  /// from history) renders read-only without any action.
  Widget? _finishAction(SessionDetailSummary? detail) {
    if (detail == null || detail.session.status != SessionStatus.running) {
      return null;
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile(
              key: const Key('saveToPlanToggle'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Save changes to plan'),
              subtitle: const Text(
                'Writes the performed values back to the plan. '
                'Off: finish without saving — the plan is not updated.',
              ),
              value: _saveToPlan,
              onChanged: _finishing
                  ? null
                  : (value) => setState(() => _saveToPlan = value),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('summaryFinishButton'),
                onPressed: _finishing ? null : _finishSession,
                icon: const Icon(Icons.check_circle_outline),
                label: Text(
                  _saveToPlan ? 'Save & finish' : 'Finish without saving',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The summary's one mutation (docs/specs/workout-session.md): ON
  /// completes the session with save-back to the plan, OFF ends it without
  /// saving. The controller performs the repository transition and stops the
  /// native foreground service; afterwards the session flow is left for
  /// `/history`, where the session now shows with its final status.
  Future<void> _finishSession() async {
    setState(() => _finishing = true);
    final controller = ref.read(sessionControllerProvider);
    try {
      if (_saveToPlan) {
        await controller.completeSession(widget.sessionId);
      } else {
        await controller.endSession(widget.sessionId);
      }
    } on StateError catch (error) {
      // The session was finished elsewhere meanwhile (e.g. from history) —
      // nothing to transition; surface why and let the user back out.
      if (!mounted) return;
      setState(() => _finishing = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    if (!mounted) return;
    // Out of the session flow entirely: the workout is done (ADR-0005).
    context.go('/history');
  }
}

/// The summary content: the plan-name snapshot, "Workout finished", the
/// totals, and one read-only card per performed exercise. Pure rendering of
/// the [SessionDetailSummary] DTO (ADR-0004); the counts and the total time
/// are derived from the snapshot, and the set rows reuse the shared
/// performed-set rendering (TASK-0013).
class _SummaryList extends StatelessWidget {
  const _SummaryList({required this.detail});

  final SessionDetailSummary detail;

  @override
  Widget build(BuildContext context) {
    final session = detail.session;
    final sets = detail.exercises.expand((e) => e.sets).toList(growable: false);
    final doneSets = sets
        .where((s) => s.status == PerformedSetStatus.done)
        .length;
    final skippedSets = sets
        .where((s) => s.status == PerformedSetStatus.skipped)
        .length;
    // An exercise counts as done when all of its sets are done — one with a
    // skipped set is not (recorded decision, docs/tasks/TASK-0021).
    final doneExercises = detail.exercises.where((e) => e.isDone).length;
    // The session runs while the summary is open (finished_at is null until
    // the bottom action fires) — the elapsed time is derived statically at
    // render, no display ticker needed for a screen the user just reads.
    final elapsedMillis =
        (session.finishedAt ?? DateTime.now().millisecondsSinceEpoch) -
        session.startedAt;
    final theme = Theme.of(context);

    return ListView(
      key: const Key('summaryList'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      children: [
        Text(
          session.planName,
          key: const Key('summaryPlanName'),
          style: theme.textTheme.titleLarge,
        ),
        Text(
          'Workout finished',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Total ${_formatElapsedTime(elapsedMillis)}',
          key: const Key('summaryTotalTime'),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Exercises $doneExercises/${detail.exercises.length} done',
          key: const Key('summaryExerciseCount'),
          style: theme.textTheme.bodyMedium,
        ),
        Text(
          'Sets $doneSets done · $skippedSets skipped · ${sets.length} total',
          key: const Key('summarySetCount'),
          style: theme.textTheme.bodyMedium,
        ),
        const Divider(height: 24),
        ...detail.exercises.map(
          (exercise) => _SummaryExerciseCard(
            key: Key('summaryExercise-${exercise.performedExerciseId}'),
            exercise: exercise,
          ),
        ),
      ],
    );
  }

  /// `h:mm:ss`, or `mm:ss` under one hour — the same shape the history
  /// screens render a session's total time with.
  String _formatElapsedTime(int millis) {
    final totalSeconds = millis < 0 ? 0 : millis ~/ 1000;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mmss =
        '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    return hours > 0 ? '$hours:$mmss' : mmss;
  }
}

/// One exercise card of the summary: the exercise name with its
/// done/set-count subtitle and every set as a read-only row — the same
/// planned/actual value label and status chip the history detail uses
/// (shared rendering, TASK-0013), so the summary reads exactly like the
/// session will look in history afterwards.
class _SummaryExerciseCard extends StatelessWidget {
  const _SummaryExerciseCard({super.key, required this.exercise});

  final PerformedExerciseSummary exercise;

  @override
  Widget build(BuildContext context) {
    final kind = exercise.exercise.trackingKind;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(exercise.exercise.name),
              subtitle: Text(
                '${exercise.doneCount}/${exercise.sets.length} sets done',
              ),
            ),
            ...exercise.sets.map(
              (set) => Container(
                key: Key('summarySet-${set.id}'),
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Set ${set.position + 1}',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const Spacer(),
                        PerformedSetStatusChip(status: set.status),
                      ],
                    ),
                    Text(
                      performedSetValueLabel(set, kind),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
