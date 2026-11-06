import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../data/tables/sessions.dart' show SessionStatus;
import '../../session/models/session_models.dart';
import '../../session/session_routes.dart' show sessionPath;
import '../history_routes.dart' show historySessionPath;
import '../models/history_models.dart';

/// One session row in the history list and the day view
/// (docs/specs/session-history.md): date, source plan name (from the
/// snapshot), the performed exercises in performed order, and the total time
/// (elapsed so far while still running). A running session is marked
/// "In progress" and carries Continue (into the in-workout flow,
/// `/session/:id`) and End actions.
///
/// Dumb widget per ADR-0004: navigation goes through the router, ending is
/// forwarded to the parent screen's [onEnd] (confirm dialog + controller
/// there).
class SessionTile extends StatelessWidget {
  const SessionTile({
    super.key,
    required this.session,
    required this.nowMillis,
    required this.onEnd,
  });

  /// The session to render (DTO from the history overview stream).
  final SessionDetailSummary session;

  /// `DateTime.now().millisecondsSinceEpoch` of the frame — the total time
  /// of a running session is elapsed-so-far against it.
  final int nowMillis;

  /// Called when the user taps End on a running session.
  final void Function(SessionDetailSummary session) onEnd;

  @override
  Widget build(BuildContext context) {
    final summary = session.session;
    final running = summary.status == SessionStatus.running;
    final started = DateTime.fromMillisecondsSinceEpoch(summary.startedAt);
    final localizations = MaterialLocalizations.of(context);
    final exerciseNames =
        session.exercises.map((e) => e.exercise.name).join(' · ');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      child: InkWell(
        key: Key('historySessionTile-${summary.id}'),
        customBorder: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        onTap: () => context.push(historySessionPath(summary.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      summary.planName,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (running) _inProgressChip(context),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${localizations.formatShortDate(started)} · '
                      '${TimeOfDay.fromDateTime(started).format(context)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  Text(
                    'Total ${formatElapsedTime(sessionTotalMillis(summary, nowMillis))}',
                    key: Key('sessionTotalTime-${summary.id}'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              if (exerciseNames.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  exerciseNames,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (running) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Spacer(),
                    TextButton(
                      key: Key('historyContinueButton-${summary.id}'),
                      onPressed: () => context.push(sessionPath(summary.id)),
                      child: const Text('Continue'),
                    ),
                    TextButton(
                      key: Key('historyEndSessionButton-${summary.id}'),
                      onPressed: () => onEnd(session),
                      child: const Text('End'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _inProgressChip(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'In progress',
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: colors.onPrimaryContainer),
      ),
    );
  }
}
