import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../plans/widgets/confirm_delete_dialog.dart';
import '../../session/models/session_models.dart';
import '../../session/providers/session_providers.dart';

/// Confirms and ends the running [session] from history — the same flow from
/// the history list, the day view, and the session detail
/// (docs/specs/session-history.md): all not-done sets are recorded as
/// skipped and the plan is not updated (docs/specs/workout-session.md).
/// The session feature's [SessionController] performs the repository
/// transition and stops the native foreground service.
///
/// Returns whether the session was ended. The confirmation button key is
/// shared by every history entry point (`historyEndSessionConfirmButton`).
Future<bool> confirmEndSession(
  BuildContext context,
  WidgetRef ref,
  SessionDetailSummary session,
) async {
  final confirmed = await showDeleteConfirmDialog(
    context,
    title: 'End without saving?',
    content: 'All not-done sets of "${session.session.planName}" are '
        'recorded as skipped and the plan is not updated.',
    confirmLabel: 'End session',
    confirmButtonKey: const Key('historyEndSessionConfirmButton'),
  );
  if (!confirmed) return false;
  await ref.read(sessionControllerProvider).endSession(session.session.id);
  return true;
}
