import 'package:flutter/material.dart';

import '../models/plan_summary.dart';

/// Horizontal plan carousel, positioned below the app bar and above the
/// exercise list (docs/specs/workout-plans.md). The selected plan is
/// highlighted; tapping a card selects it and switches the exercise list
/// below.
///
/// TASK-0022: the panels are compact (name-only cards, roughly half the
/// previous vertical space) and carry no inline action buttons. The secondary
/// plan actions — rename, reorder-mode entry (TASK-0017), delete — open via a
/// LONG-PRESS on the plan name ([onActions]); creating plans, selecting them
/// and starting the workout stay directly reachable on the plan screen.
///
/// Reordering happens only in the explicit plan reorder mode
/// ([PlanReorderList]) — never by dragging here.
class PlanCarousel extends StatelessWidget {
  const PlanCarousel({
    super.key,
    required this.plans,
    required this.selectedId,
    required this.onSelect,
    required this.onActions,
  });

  final List<PlanSummary> plans;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  /// Opens the plan's actions sheet (rename / reorder / delete) — the
  /// long-press entry point of TASK-0022.
  final ValueChanged<PlanSummary> onActions;

  @override
  Widget build(BuildContext context) {
    // Compact panel height (TASK-0022): down from the previous 112 so the
    // exercise list below gets more room.
    return SizedBox(
      height: 72,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: plans.length,
        itemBuilder: (context, index) {
          final plan = plans[index];
          return _PlanCard(
            key: Key('planCard-${plan.id}'),
            plan: plan,
            selected: plan.id == selectedId,
            onSelect: () => onSelect(plan.id),
            onActions: () => onActions(plan),
          );
        },
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    super.key,
    required this.plan,
    required this.selected,
    required this.onSelect,
    required this.onActions,
  });

  final PlanSummary plan;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onActions;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onSelect,
      // TASK-0022: a long-press on the plan name (the card's whole surface is
      // the name) opens the actions sheet; rename/delete/reorder stay off the
      // compact panel.
      onLongPress: onActions,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        color: selected
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest,
        child: Container(
          width: 160,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.centerLeft,
          child: Text(
            plan.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      ),
    );
  }
}

/// Vertical drag-reorder list of the plans, shown while the plan reorder mode
/// is active (explicit mode — docs/specs/workout-plans.md). It replaces the
/// carousel so plan reordering cannot happen by accident, and collapses back
/// to the carousel when the mode is left.
class PlanReorderList extends StatelessWidget {
  const PlanReorderList({
    super.key,
    required this.plans,
    required this.onReorder,
  });

  final List<PlanSummary> plans;
  final ValueChanged<List<String>> onReorder;

  void _handleReorder(int oldIndex, int newIndex) {
    // ReorderableListView's [newIndex] is the insertion slot *after* the
    // moved item when dragging down — convert it to the actual target index
    // (standard correction).
    if (newIndex > oldIndex) newIndex -= 1;
    final ids = plans.map((p) => p.id).toList();
    final id = ids.removeAt(oldIndex);
    ids.insert(newIndex, id);
    onReorder(ids);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: (plans.length * 56.0).clamp(56.0, 240.0).toDouble(),
      child: ReorderableListView.builder(
        buildDefaultDragHandles: false,
        itemCount: plans.length,
        // `onReorderItem` (the replacement for the deprecated `onReorder`)
        // never fires for drags started from a custom
        // [ReorderableDragStartListener] handle in this Flutter version —
        // verified by an isolation test, so the deprecated callback is the
        // working API here.
        // ignore: deprecated_member_use
        onReorder: _handleReorder,
        itemBuilder: (context, index) {
          final plan = plans[index];
          return ListTile(
            key: Key('planReorderItem-${plan.id}'),
            title: Text(plan.name),
            leading: ReorderableDragStartListener(
              key: Key('planReorderHandle-${plan.id}'),
              index: index,
              child: const Icon(Icons.drag_handle),
            ),
          );
        },
      ),
    );
  }
}
