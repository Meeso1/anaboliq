import 'package:flutter/material.dart';

/// Route path of the new-session screen. Pushed outside the navigation shell
/// (ADR-0005), from the plans screen's "Start workout" action. The query
/// parameter `planId` carries the plan the session is started from.
const sessionNewRoute = '/session/new';

/// Placeholder for the in-workout session flow — **TASK-0002 territory**.
///
/// This screen only proves the navigation wiring (TASK-0001): the plans
/// screen pushes `/session/new?planId=...` outside the shell, and this screen
/// renders standalone (no bottom navigation bar). All actual session
/// behavior — starting a session from the plan snapshot, the running
/// workout UI, the foreground-service timer — is implemented in TASK-0002
/// (docs/specs/workout-session.md).
class SessionPlaceholderScreen extends StatelessWidget {
  const SessionPlaceholderScreen({super.key, required this.planId});

  /// The plan the session would be started from (`/session/new?planId=...`).
  final String? planId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Workout')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'The workout session flow is implemented in TASK-0002.',
              textAlign: TextAlign.center,
            ),
            if (planId != null)
              Text(
                'Starting from plan: $planId',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
