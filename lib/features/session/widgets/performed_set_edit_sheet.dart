import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/tables/exercises.dart';
import '../../exercises/widgets/tracking_kind_label.dart';
import '../models/session_models.dart';

/// Opens the editor for a performed set's **actual** values as a modal
/// bottom sheet. Editing is allowed before and after the set is marked done
/// (docs/specs/workout-session.md) — the fields start from the logged
/// actual values, falling back to the set's planned target when nothing was
/// logged yet. Only the fields of the exercise's tracking kind are shown.
///
/// Saving writes through to the database immediately
/// (controller.updateSetValues); dismissing discards the changes.
Future<void> showPerformedSetEditor(
  BuildContext context, {
  required PerformedSetSummary set,
  required TrackingKind trackingKind,
  required Future<void> Function({
    int? actualReps,
    int? actualDurationSeconds,
    double? actualDistance,
    double? actualWeight,
  }) onSave,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _PerformedSetEditorSheet(
      set: set,
      trackingKind: trackingKind,
      onSave: onSave,
    ),
  );
}

class _PerformedSetEditorSheet extends StatefulWidget {
  const _PerformedSetEditorSheet({
    required this.set,
    required this.trackingKind,
    required this.onSave,
  });

  final PerformedSetSummary set;
  final TrackingKind trackingKind;
  final Future<void> Function({
    int? actualReps,
    int? actualDurationSeconds,
    double? actualDistance,
    double? actualWeight,
  }) onSave;

  @override
  State<_PerformedSetEditorSheet> createState() =>
      _PerformedSetEditorSheetState();
}

class _PerformedSetEditorSheetState extends State<_PerformedSetEditorSheet> {
  late final TextEditingController _reps;
  late final TextEditingController _weight;
  late final TextEditingController _duration;
  late final TextEditingController _distance;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final set = widget.set;
    _reps = TextEditingController(text: _intText(set.actualReps));
    _weight = TextEditingController(text: _doubleText(set.actualWeight));
    _duration =
        TextEditingController(text: _intText(set.actualDurationSeconds));
    _distance = TextEditingController(text: _doubleText(set.actualDistance));
  }

  @override
  void dispose() {
    _reps.dispose();
    _weight.dispose();
    _duration.dispose();
    _distance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.onSave(
        actualReps: _parseInt(_reps.text),
        actualWeight: _parseDouble(_weight.text),
        actualDurationSeconds: _parseInt(_duration.text),
        actualDistance: _parseDouble(_distance.text),
      );
    } finally {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Set ${widget.set.position + 1} — actual values',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                trackingKindLabel(widget.trackingKind),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              switch (widget.trackingKind) {
                TrackingKind.repsWeight => Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('setEditRepsField'),
                          controller: _reps,
                          decoration: const InputDecoration(
                            labelText: 'Reps',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: const Key('setEditWeightField'),
                          controller: _weight,
                          decoration: const InputDecoration(
                            labelText: 'Weight (kg)',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                TrackingKind.time => TextField(
                    key: const Key('setEditDurationField'),
                    controller: _duration,
                    decoration: const InputDecoration(
                      labelText: 'Duration (s)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                TrackingKind.distance => TextField(
                    key: const Key('setEditDistanceField'),
                    controller: _distance,
                    decoration: const InputDecoration(
                      labelText: 'Distance (m)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                  ),
              },
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('setEditSaveButton'),
                onPressed: _saving ? null : _save,
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _intText(int? value) => value?.toString() ?? '';

String _doubleText(double? value) {
  if (value == null) return '';
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();
}

int? _parseInt(String text) => int.tryParse(text.trim());

double? _parseDouble(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));
