import 'package:flutter/material.dart';

import '../models/plan_summary.dart';

/// A secondary plan action offered in the plan actions sheet (TASK-0022).
enum PlanAction { rename, reorder, delete }

/// Opens the plan actions bottom sheet for [plan] and returns the chosen
/// [PlanAction] (or `null` when the sheet is dismissed).
///
/// TASK-0022: rename, the explicit reorder-mode entry (TASK-0017) and delete
/// are secondary actions behind the long-press on the plan name — the compact
/// carousel panel itself stays clean. Deletion still goes through the shared
/// confirmation dialog, and the reorder entry only appears when there is
/// something to reorder ([canReorder]).
Future<PlanAction?> showPlanActionsSheet(
  BuildContext context, {
  required PlanSummary plan,
  required bool canReorder,
}) {
  return showModalBottomSheet<PlanAction>(
    context: context,
    showDragHandle: true,
    builder: (_) => _PlanActionsSheet(plan: plan, canReorder: canReorder),
  );
}

class _PlanActionsSheet extends StatelessWidget {
  const _PlanActionsSheet({required this.plan, required this.canReorder});

  final PlanSummary plan;
  final bool canReorder;

  void _choose(BuildContext context, PlanAction action) =>
      Navigator.of(context).pop(action);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              plan.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          ListTile(
            key: Key('planActionRename-${plan.id}'),
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Rename plan'),
            onTap: () => _choose(context, PlanAction.rename),
          ),
          if (canReorder)
            ListTile(
              key: Key('planActionReorder-${plan.id}'),
              // Same reorder icon as the exercise-reorder toggle (TASK-0017).
              leading: const Icon(Icons.reorder),
              title: const Text('Reorder plans'),
              onTap: () => _choose(context, PlanAction.reorder),
            ),
          ListTile(
            key: Key('planActionDelete-${plan.id}'),
            leading: const Icon(Icons.delete_outline),
            title: const Text('Delete plan'),
            onTap: () => _choose(context, PlanAction.delete),
          ),
        ],
      ),
    );
  }
}
