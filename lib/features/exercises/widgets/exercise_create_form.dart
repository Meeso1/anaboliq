import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/tables/exercises.dart';
import '../models/exercise_summary.dart';
import '../providers/exercises_providers.dart';
import 'tracking_kind_label.dart';

/// Preset colors (ARGB ints) the user can attach to a custom exercise.
/// Exported so tests can reference the same palette.
const List<int> kExerciseColorPresets = [
  0xFFE53935, // red
  0xFFFB8C00, // orange
  0xFFFDD835, // yellow
  0xFF43A047, // green
  0xFF00ACC1, // teal
  0xFF1E88E5, // blue
  0xFF8E24AA, // purple
];

/// Form for creating a new custom (immutable) exercise definition.
///
/// Dumb widget per ADR-0004: it only collects input, validates that the name
/// is non-empty, and forwards to [ExerciseLibraryController]. On success it
/// pops with the created [ExerciseSummary] (or reports it via [onCreated]
/// when embedded in a screen that does not want a pop).
class ExerciseCreateForm extends ConsumerStatefulWidget {
  const ExerciseCreateForm({super.key, this.onCreated, this.onCancel});

  /// Called with the newly created exercise. When null, the form pops the
  /// current route with the exercise as result.
  final ValueChanged<ExerciseSummary>? onCreated;

  /// Called when the user cancels. When null, the form pops the current
  /// route with `null`.
  final VoidCallback? onCancel;

  @override
  ConsumerState<ExerciseCreateForm> createState() => _ExerciseCreateFormState();
}

class _ExerciseCreateFormState extends ConsumerState<ExerciseCreateForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _muscleAreaController = TextEditingController();

  /// Tracking kind is required (domain-glossary.md); a sensible default is
  /// preselected so the field is never left unset.
  TrackingKind _trackingKind = TrackingKind.repsWeight;
  int? _color;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _muscleAreaController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) return;

    try {
      final exercise = await ref.read(exerciseLibraryControllerProvider)
          .createCustomExercise(
        name: _nameController.text,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        trackingKind: _trackingKind,
        muscleArea: _muscleAreaController.text.trim().isEmpty
            ? null
            : _muscleAreaController.text.trim(),
        color: _color,
      );
      if (!mounted) return;
      if (widget.onCreated != null) {
        widget.onCreated!(exercise);
      } else {
        Navigator.of(context).pop(exercise);
      }
    } on ArgumentError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message?.toString() ?? 'Invalid input')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const Key('exerciseCreateNameField'),
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Name *',
                hintText: 'e.g. Bench press',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Name is required';
                }
                return null;
              },
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('exerciseCreateDescriptionField'),
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
              maxLines: 2,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            Text(
              'Tracking kind',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SegmentedButton<TrackingKind>(
              segments: [
                for (final kind in TrackingKind.values)
                  ButtonSegment(
                    value: kind,
                    label: Text(trackingKindLabel(kind)),
                  ),
              ],
              selected: {_trackingKind},
              onSelectionChanged: (selection) =>
                  setState(() => _trackingKind = selection.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('exerciseCreateMuscleField'),
              controller: _muscleAreaController,
              decoration: const InputDecoration(
                labelText: 'Trained muscle / area (optional)',
                hintText: 'e.g. Chest, triceps',
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            Text('Color (optional)', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < kExerciseColorPresets.length; i++)
                  _ColorSwatch(
                    key: Key('exerciseColorSwatch-$i'),
                    color: Color(kExerciseColorPresets[i]),
                    selected: _color == kExerciseColorPresets[i],
                    onTap: () => setState(
                        // Tapping the selected swatch clears the color again.
                        () => _color = _color == kExerciseColorPresets[i]
                            ? null
                            : kExerciseColorPresets[i]),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      if (widget.onCancel != null) {
                        widget.onCancel!();
                      } else {
                        Navigator.of(context).pop();
                      }
                    },
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const Key('exerciseCreateSaveButton'),
                    onPressed: _save,
                    child: const Text('Create exercise'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A single selectable color circle.
class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: selected
              ? Border.all(
                  color: Theme.of(context).colorScheme.onSurface,
                  width: 3,
                )
              : null,
        ),
        child: selected
            ? Icon(
                Icons.check,
                size: 18,
                color: color.computeLuminance() > 0.5
                    ? Colors.black
                    : Colors.white,
              )
            : null,
      ),
    );
  }
}
