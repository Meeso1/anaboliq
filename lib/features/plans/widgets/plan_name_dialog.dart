import 'package:flutter/material.dart';

/// Shows the shared create/rename dialog and returns the entered (trimmed)
/// plan name, or `null` when the dialog was cancelled.
///
/// The save action stays disabled while the name is blank — a plan name is
/// required and non-empty (docs/specs/workout-plans.md).
Future<String?> showPlanNameDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String? initialName,
}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => _PlanNameDialog(
      title: title,
      confirmLabel: confirmLabel,
      initialName: initialName,
    ),
  );
}

class _PlanNameDialog extends StatefulWidget {
  const _PlanNameDialog({
    required this.title,
    required this.confirmLabel,
    this.initialName,
  });

  final String title;
  final String confirmLabel;
  final String? initialName;

  @override
  State<_PlanNameDialog> createState() => _PlanNameDialogState();
}

class _PlanNameDialogState extends State<_PlanNameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialName ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isValid => _controller.text.trim().isNotEmpty;

  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('planNameField'),
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Plan name'),
        onChanged: (_) => setState(() {}),
        onSubmitted: _isValid ? (_) => _submit() : null,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('planSaveButton'),
          onPressed: _isValid ? _submit : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
