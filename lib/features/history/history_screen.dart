import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../session/models/session_models.dart';
import 'history_routes.dart';
import 'models/history_models.dart';
import 'providers/history_providers.dart';
import 'widgets/history_calendar.dart';
import 'widgets/session_actions.dart';
import 'widgets/session_tile.dart';

/// The History tab (TASK-0003, docs/specs/session-history.md): a month
/// calendar marking the days with sessions (orientation; selecting a day
/// navigates to that day's sessions) above the chronological session list
/// (date, source plan name, performed exercises in performed order, total
/// time). Running sessions are marked "In progress" and can be continued or
/// ended right from the list.
///
/// Dumb widget per ADR-0004: it renders the [historyOverviewProvider] stream
/// (session snapshots only) and forwards intents; ending a running session
/// goes through the session feature's [sessionControllerProvider], which
/// calls the repository (not-done sets recorded as skipped, plan untouched)
/// and stops the foreground service.
///
/// A one-second display ticker keeps the elapsed-so-far time of running
/// sessions fresh; everything else is derived from the persisted timestamps.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// Month shown in the calendar; starts at the current month.
  DateTime _displayedMonth = dayKeyOf(DateTime.now());

  /// The calendar day selected last (highlighted after returning from the
  /// day view).
  DateTime? _selectedDay;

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
      appBar: AppBar(title: const Text('History')),
      body: overviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text('Failed to load history: $error')),
        data: (sessions) {
          final byDay = sessionsByDay(sessions);
          return Column(
            children: [
              HistoryCalendar(
                month: _displayedMonth,
                markedDays: byDay.keys.toSet(),
                selectedDay: _selectedDay,
                today: dayKeyOf(DateTime.now()),
                onDaySelected: (day) {
                  setState(() => _selectedDay = day);
                  context.push(historyDayPath(day));
                },
                onMonthChanged: (month) =>
                    setState(() => _displayedMonth = month),
              ),
              const Divider(height: 1),
              Expanded(child: _buildSessionList(sessions)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSessionList(List<SessionDetailSummary> sessions) {
    if (sessions.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No sessions yet.\nStart a workout from a plan.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      key: const Key('historySessionList'),
      padding: const EdgeInsets.only(bottom: 8),
      itemCount: sessions.length,
      itemBuilder: (context, index) {
        final session = sessions[index];
        return SessionTile(
          session: session,
          nowMillis: DateTime.now().millisecondsSinceEpoch,
          onEnd: (session) => confirmEndSession(context, ref, session),
        );
      },
    );
  }
}
