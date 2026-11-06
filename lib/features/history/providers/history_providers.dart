import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../data/providers.dart';
import '../../session/models/session_models.dart';

part 'history_providers.g.dart';

/// Live overview of every non-deleted session in every status, newest first,
/// each with its performed exercises (in performed order, including session
/// reordering) and their sets — the single stream behind the history
/// calendar, list, and day views (docs/specs/session-history.md).
///
/// Emits [SessionDetailSummary] DTOs (feature-layer DTO convention,
/// TASK-0010), mapped from the repository's joined drift rows. Everything is
/// rendered from the session snapshot, so later plan edits or deletion never
/// change what history shows; the referenced exercise definitions resolve
/// even when soft-deleted from the library (repository guarantee, ADR-0002).
@riverpod
Stream<List<SessionDetailSummary>> historyOverview(Ref ref) {
  return ref
      .watch(sessionsRepositoryProvider)
      .watchSessionHistory()
      .map(
        (details) => details
            .map(SessionDetailSummary.fromRepository)
            .toList(growable: false),
      );
}
