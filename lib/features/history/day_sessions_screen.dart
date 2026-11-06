import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session/models/session_models.dart';
import 'models/history_models.dart';
import 'providers/history_providers.dart';
import 'widgets/session_actions.dart';
import 'widgets/session_tile.dart';

/// The day view (`/history/day/:date`, pushed outside the shell per
/// ADR-0005): every session that started on the given local calendar day,
/// newest first. Reached by selecting a day in the history calendar; the
/// back button returns to the history tab.
///
/// Renders from the same [historyOverviewProvider] snapshot stream as the
/// history tab and reuses [SessionTile] — running sessions carry the same
/// Continue/End actions here (docs/specs/session-history.md).
class DaySessionsScreen extends ConsumerStatefulWidget {
  const DaySessionsScreen({super.key, required this.day});

  /// The local calendar day to show (midnight of that day).
  final DateTime day;

  @override
  ConsumerState<DaySessionsScreen> createState() => _DaySessionsScreenState();
}

class _DaySessionsScreenState extends ConsumerState<DaySessionsScreen> {
  /// Display ticker for running sessions' elapsed-so-far time.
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
    final overviewAsync = ref.watch(historyOverviewProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          MaterialLocalizations.of(context).formatFullDate(widget.day),
        ),
      ),
      body: overviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text('Failed to load history: $error')),
        data: (sessions) {
          final daySessions =
              sessionsByDay(sessions)[widget.day] ??
              const <SessionDetailSummary>[];
          if (daySessions.isEmpty) {
            return const Center(child: Text('No sessions on this day.'));
          }
          return ListView.builder(
            key: const Key('daySessionList'),
            padding: const EdgeInsets.only(bottom: 8),
            itemCount: daySessions.length,
            itemBuilder: (context, index) {
              final session = daySessions[index];
              return SessionTile(
                session: session,
                nowMillis: DateTime.now().millisecondsSinceEpoch,
                onEnd: (session) => confirmEndSession(context, ref, session),
              );
            },
          );
        },
      ),
    );
  }
}
