import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/tables/sessions.dart' show SessionStatus;
import '../session/models/session_models.dart';
import '../session/providers/session_providers.dart';
import '../session/session_routes.dart' show sessionPath;
import 'models/history_models.dart';
import 'widgets/session_actions.dart';
import 'widgets/session_detail_exercise_card.dart';

/// The session detail view (`/history/session/:id`, pushed outside the shell
/// per ADR-0005): date, source plan name (snapshot), the performed exercises
/// with their sets (planned vs actual values, done/skipped/pending status)
/// and the total time — rendered purely from the session snapshot, unaffected
/// by later plan edits or deletion (docs/specs/session-history.md).
///
/// Read-only for completed and ended sessions. A running session shows
/// "In progress" plus Continue (into the in-workout flow, `/session/:id`)
/// and End actions (confirmed; all not-done sets recorded as skipped, plan
/// untouched).
class SessionDetailScreen extends ConsumerStatefulWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<SessionDetailScreen> createState() =>
      _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  /// Display ticker for a running session's elapsed-so-far total time.
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(sessionDetailProvider(widget.sessionId));
    return Scaffold(
      appBar: AppBar(title: const Text('Session')),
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
          return Column(
            children: [
              _DetailHeader(session: detail.session),
              Expanded(
                child: detail.exercises.isEmpty
                    ? const Center(child: Text('No exercises in this session.'))
                    : ListView.builder(
                        key: const Key('historyDetailExerciseList'),
                        padding: const EdgeInsets.only(bottom: 8),
                        itemCount: detail.exercises.length,
                        itemBuilder: (context, index) {
                          final exercise = detail.exercises[index];
                          return SessionDetailExerciseCard(
                            key: Key(
                              'historyDetailExercise-'
                              '${exercise.performedExerciseId}',
                            ),
                            exercise: exercise,
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: _runningActions(detailAsync.value),
    );
  }

  /// The Continue/End action bar while the session is still running;
  /// `null` otherwise (read-only view for completed/ended sessions).
  Widget? _runningActions(SessionDetailSummary? detail) {
    if (detail == null ||
        detail.session.status != SessionStatus.running) {
      return null;
    }
    return _RunningActions(
      onContinue: () => context.push(sessionPath(widget.sessionId)),
      onEnd: () => confirmEndSession(context, ref, detail),
    );
  }

  // (End intent lives in widgets/session_actions.dart — shared with the
  // history list and the day view, ADR-0004.)
}

/// Header of the detail view: the plan-name snapshot, the start date/time,
/// the in-progress marker while running, and the total time derived from
/// `started_at`/`finished_at` (ADR-0002 rule 4).
class _DetailHeader extends StatelessWidget {
  const _DetailHeader({required this.session});

  final SessionSummary session;

  @override
  Widget build(BuildContext context) {
    final started = DateTime.fromMillisecondsSinceEpoch(session.startedAt);
    final localizations = MaterialLocalizations.of(context);
    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    final total = formatElapsedTime(sessionTotalMillis(session, nowMillis));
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
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (session.status == SessionStatus.running)
                const Text(
                  'In progress',
                  style: TextStyle(color: Colors.blue),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${localizations.formatShortDate(started)} · '
            '${TimeOfDay.fromDateTime(started).format(context)}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          Text(
            'Total $total',
            key: const Key('sessionDetailTotalTime'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Action bar of a running session's detail: continue into the in-workout
/// flow or end without saving (the same transitions the in-workout screen
/// offers, reachable from history).
class _RunningActions extends StatelessWidget {
  const _RunningActions({required this.onContinue, required this.onEnd});

  final VoidCallback onContinue;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('historyDetailEndButton'),
                onPressed: onEnd,
                child: const Text('End'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                key: const Key('historyDetailContinueButton'),
                onPressed: onContinue,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
