import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/session_providers.dart';

/// The post-session summary route (`/session/:id/summary`), reached via the
/// in-workout screen's prominent **Finish** action once no set is pending
/// anymore (TASK-0020 wired the route; the screen is reached, the session
/// stays running).
///
/// **Stub (TASK-0020):** the Finish flow's navigation entry only. The actual
/// summary content and the complete-vs-end decision ("save changes to the
/// plan" toggle) are implemented by TASK-0021 — nothing here mutates session
/// state, so back navigation simply returns to the running workout.
class SessionSummaryScreen extends ConsumerWidget {
  const SessionSummaryScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(sessionDetailProvider(sessionId));
    final planName = detailAsync.value?.session.planName;
    return Scaffold(
      key: const Key('sessionSummaryScreen'),
      appBar: AppBar(title: const Text('Workout summary')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.flag, size: 48),
              const SizedBox(height: 16),
              Text(
                planName == null ? 'Workout finished' : '"$planName" finished',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Every set is resolved. The summary details and the '
                'save-to-plan toggle are implemented by TASK-0021.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
