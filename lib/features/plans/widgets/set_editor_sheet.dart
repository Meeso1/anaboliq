import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/plans_repository.dart' show PlannedSetInput;
import '../../../data/tables/exercises.dart';
import '../models/plan_detail.dart';
import '../providers/plans_providers.dart';

/// Opens the set editor for [plannedExercise] as a modal bottom sheet: add or
/// remove sets and edit their target values (reps / duration / weight /
/// distance, following the exercise's tracking kind — workout-plans.md).
///
/// Edits are staged locally in the sheet and applied to the repository when
/// the user taps "Done"; dismissing the sheet discards them.
Future<void> showSetEditor(
  BuildContext context,
  PlannedExerciseSummary plannedExercise,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => SetEditorSheet(plannedExercise: plannedExercise),
  );
}

class SetEditorSheet extends ConsumerStatefulWidget {
  const SetEditorSheet({super.key, required this.plannedExercise});

  final PlannedExerciseSummary plannedExercise;

  @override
  ConsumerState<SetEditorSheet> createState() => _SetEditorSheetState();
}

class _SetEditorSheetState extends ConsumerState<SetEditorSheet> {
  late final List<_SetDraft> _drafts =
      widget.plannedExercise.sets.map(_SetDraft.existing).toList();
  final List<String> _removedSetIds = [];
  int _newDraftCounter = 0;
  bool _saving = false;

  TrackingKind get _kind => widget.plannedExercise.exercise.trackingKind;

  @override
  void dispose() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<void> _addSet() async {
    // TASK-0023: new staged sets come from the same history-aware default as
    // the add-exercise flow (TASK-0016) — pre-filled, still editable.
    final controller = ref.read(plansControllerProvider);
    final input = await controller
        .defaultPlannedSetInputFor(widget.plannedExercise.exercise);
    if (!mounted) return;
    setState(() {
      _drafts.add(_SetDraft.staged('new-${_newDraftCounter++}', input));
    });
  }

  void _removeDraft(_SetDraft draft) {
    setState(() {
      _drafts.remove(draft);
      if (draft.id != null) _removedSetIds.add(draft.id!);
    });
  }

  /// Persists the staged edits: removes deleted sets, inserts new ones and
  /// updates the remaining ones. New sets are inserted with the values they
  /// were staged with — the shared history-aware default (TASK-0023/0016),
  /// possibly edited by the user.
  Future<void> _apply() async {
    if (_saving) return;
    setState(() => _saving = true);
    final controller = ref.read(plansControllerProvider);
    for (final setId in _removedSetIds) {
      await controller.deletePlannedSet(setId);
    }
    for (final draft in _drafts) {
      final input = draft.input();
      if (draft.id == null) {
        await controller.addPlannedSet(
          widget.plannedExercise.plannedExerciseId,
          input,
        );
      } else {
        // Null values in [input] leave the column unchanged (see
        // [PlansController.updatePlannedSet]); clearing a value is not
        // supported — overwrite it instead.
        await controller.updatePlannedSet(
          draft.id!,
          reps: input.reps,
          durationSeconds: input.durationSeconds,
          distance: input.distance,
          weight: input.weight,
        );
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Edit sets · ${widget.plannedExercise.exercise.name}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    if (_drafts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'No sets yet. Add one below.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      ..._drafts.map(_buildDraftRow),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: OutlinedButton.icon(
                  key: const Key('setEditorAddSetButton'),
                  icon: const Icon(Icons.add),
                  label: const Text('Add set'),
                  onPressed: _addSet,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                  key: const Key('setEditorDoneButton'),
                  onPressed: _saving ? null : _apply,
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One staged set row: the value fields of the exercise's tracking kind
  /// plus a per-set remove button.
  Widget _buildDraftRow(_SetDraft draft) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          ...switch (_kind) {
            TrackingKind.repsWeight => [
                Expanded(
                  child: _buildField(
                    fieldKey: Key('setEditorRepsField-${draft.key}'),
                    controller: draft.reps,
                    label: 'Reps',
                    integer: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildField(
                    fieldKey: Key('setEditorWeightField-${draft.key}'),
                    controller: draft.weight,
                    label: 'Weight (kg)',
                  ),
                ),
              ],
            TrackingKind.time => [
                Expanded(
                  child: _buildField(
                    fieldKey: Key('setEditorDurationField-${draft.key}'),
                    controller: draft.duration,
                    label: 'Duration (s)',
                    integer: true,
                  ),
                ),
              ],
            TrackingKind.distance => [
                Expanded(
                  child: _buildField(
                    fieldKey: Key('setEditorDistanceField-${draft.key}'),
                    controller: draft.distance,
                    label: 'Distance (m)',
                  ),
                ),
              ],
          },
          IconButton(
            key: Key('setEditorDeleteSetButton-${draft.key}'),
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Remove set',
            onPressed: () => _removeDraft(draft),
          ),
        ],
      ),
    );
  }

  TextField _buildField({
    required Key fieldKey,
    required TextEditingController controller,
    required String label,
    bool integer = false,
  }) {
    return TextField(
      key: fieldKey,
      controller: controller,
      keyboardType:
          TextInputType.numberWithOptions(decimal: !integer, signed: false),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          integer ? RegExp(r'[0-9]') : RegExp(r'[0-9.,]'),
        ),
      ],
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }
}

/// One staged set in the editor: its database id (`null` while it is a new,
/// not-yet-persisted set) plus text controllers for each possible value
/// column. Only the fields of the tracking kind are shown, but all four
/// controllers exist so drafts stay uniform.
class _SetDraft {
  _SetDraft({
    required this.key,
    required this.id,
    required this.reps,
    required this.weight,
    required this.duration,
    required this.distance,
  });

  _SetDraft.existing(PlannedSetSummary set)
      : this(
          key: set.id,
          id: set.id,
          reps: TextEditingController(text: _intText(set.reps)),
          weight: TextEditingController(text: _doubleText(set.weight)),
          duration: TextEditingController(text: _intText(set.durationSeconds)),
          distance: TextEditingController(text: _doubleText(set.distance)),
        );

  /// A staged new set, pre-filled with the shared default values
  /// ([PlansController.defaultPlannedSetInputFor], TASK-0023) — the fields
  /// remain editable.
  _SetDraft.staged(String key, PlannedSetInput input)
      : this(
          key: key,
          id: null,
          reps: TextEditingController(text: _intText(input.reps)),
          weight: TextEditingController(text: _doubleText(input.weight)),
          duration:
              TextEditingController(text: _intText(input.durationSeconds)),
          distance: TextEditingController(text: _doubleText(input.distance)),
        );

  /// Stable key for widget keys: the set id for persisted sets, a synthetic
  /// `new-<n>` key for staged new sets.
  final String key;

  /// Database id of a persisted set, or `null` for a staged new set.
  final String? id;

  final TextEditingController reps;
  final TextEditingController weight;
  final TextEditingController duration;
  final TextEditingController distance;

  void dispose() {
    reps.dispose();
    weight.dispose();
    duration.dispose();
    distance.dispose();
  }

  /// Parses the staged text into the repository's [PlannedSetInput]; blank
  /// (or unparseable) fields become `null`.
  PlannedSetInput input() => PlannedSetInput(
        reps: _parseInt(reps.text),
        durationSeconds: _parseInt(duration.text),
        distance: _parseDouble(distance.text),
        weight: _parseDouble(weight.text),
      );

  static int? _parseInt(String text) => int.tryParse(text.trim());

  static double? _parseDouble(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  static String _intText(int? value) => value?.toString() ?? '';

  static String _doubleText(double? value) {
    if (value == null) return '';
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : '$value';
  }
}
