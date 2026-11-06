import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/exercise_summary.dart';
import '../providers/exercises_providers.dart';
import 'exercise_create_form.dart';
import 'tracking_kind_label.dart';

/// Opens the exercise picker as a modal bottom sheet and returns the chosen
/// [ExerciseSummary] (or `null` when dismissed).
///
/// Route-agnostic (ADR-0005): this is the only entry point from a route — the
/// sheet content itself ([ExercisePickerSheet]) is a plain widget that
/// TASK-0001 can embed directly in the plan screen flow later. Per ADR-0005
/// there is no Exercises tab: the library and its management live inside this
/// picker flow.
Future<ExerciseSummary?> showExercisePicker(BuildContext context) {
  return showModalBottomSheet<ExerciseSummary>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const ExercisePickerSheet(),
  );
}

/// The exercise picker content: the library of defined exercises plus the
/// "create custom exercise" flow and library management (soft delete).
///
/// Dumb widget per ADR-0004: it renders the [activeExercisesProvider] stream
/// and forwards intents to the [ExerciseLibraryController].
class ExercisePickerSheet extends ConsumerStatefulWidget {
  const ExercisePickerSheet({super.key, this.onPicked});

  /// Called with the chosen exercise. When null, the sheet pops the current
  /// route with the exercise as result.
  final ValueChanged<ExerciseSummary>? onPicked;

  @override
  ConsumerState<ExercisePickerSheet> createState() =>
      _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends ConsumerState<ExercisePickerSheet> {
  bool _showCreateForm = false;

  void _pick(ExerciseSummary exercise) {
    if (widget.onPicked != null) {
      widget.onPicked!(exercise);
    } else {
      Navigator.of(context).pop(exercise);
    }
  }

  Future<void> _confirmSoftDelete(ExerciseSummary exercise) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "${exercise.name}"?'),
        content: const Text(
          'The exercise will be hidden from the library and pickers. Plans '
          'and past sessions that use it keep working as before.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('exerciseDeleteConfirmButton'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await ref.read(exerciseLibraryControllerProvider).softDelete(exercise.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: _showCreateForm
              ? ExerciseCreateForm(
                  onCreated: _pick,
                  onCancel: () => setState(() => _showCreateForm = false),
                )
              : _buildLibrary(context),
        ),
      ),
    );
  }

  Widget _buildLibrary(BuildContext context) {
    final exercisesAsync = ref.watch(activeExercisesProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Add exercise',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Flexible(
          child: exercisesAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (error, stackTrace) => Padding(
              padding: const EdgeInsets.all(16),
              child: Center(child: Text('Failed to load exercises: $error')),
            ),
            data: (exercises) => exercises.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'Your library is empty. Create a custom exercise '
                        'below — you can reuse it in other plans.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    key: const Key('exercisePickerList'),
                    shrinkWrap: true,
                    itemCount: exercises.length,
                    itemBuilder: (context, index) => _ExerciseTile(
                      exercise: exercises[index],
                      onPick: () => _pick(exercises[index]),
                      onDelete: () => _confirmSoftDelete(exercises[index]),
                    ),
                  ),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            key: const Key('exercisePickerCreateButton'),
            icon: const Icon(Icons.add),
            label: const Text('Create custom exercise'),
            onPressed: () => setState(() => _showCreateForm = true),
          ),
        ),
      ],
    );
  }
}

/// One library row: identity, tracking kind, metadata and the soft-delete
/// management action.
class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile({
    required this.exercise,
    required this.onPick,
    required this.onDelete,
  });

  final ExerciseSummary exercise;
  final VoidCallback onPick;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = [
      trackingKindLabel(exercise.trackingKind),
      if (exercise.muscleArea != null && exercise.muscleArea!.isNotEmpty)
        exercise.muscleArea!,
    ];

    return ListTile(
      key: Key('exerciseTile-${exercise.id}'),
      onTap: onPick,
      leading: exercise.color == null
          ? const Icon(Icons.fitness_center)
          : CircleAvatar(
              radius: 14,
              backgroundColor: Color(exercise.color!),
            ),
      title: Text(exercise.name),
      subtitle: subtitleParts.isEmpty ? null : Text(subtitleParts.join(' · ')),
      trailing: IconButton(
        key: Key('exerciseDeleteButton-${exercise.id}'),
        icon: const Icon(Icons.delete_outline),
        tooltip: 'Delete exercise',
        onPressed: onDelete,
      ),
    );
  }
}
