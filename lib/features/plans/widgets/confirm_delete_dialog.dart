import 'package:flutter/material.dart';

/// Shows the shared delete-confirmation dialog and returns whether the user
/// confirmed. Dismissing the dialog (back button / tapping outside) counts as
/// "not confirmed" — deletion is always an explicit confirmation
/// (docs/specs/workout-plans.md).
Future<bool> showDeleteConfirmDialog(
  BuildContext context, {
  required String title,
  required String content,
  Key? confirmButtonKey,
  String confirmLabel = 'Delete',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: confirmButtonKey,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
