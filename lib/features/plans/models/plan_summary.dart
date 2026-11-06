import '../../../data/database.dart';

/// UI-facing representation of a plan — a carousel entry on the plans screen.
///
/// Feature-layer DTO convention (TASK-0010): providers must never expose
/// drift-generated row types in their signatures, because `riverpod_generator`
/// cannot emit code for types declared in drift's generated `part` file
/// (`data/database.g.dart`). Feature models in
/// `lib/features/<feature>/models/` are plain Dart classes mapped from drift
/// rows (see [fromRow]); provider and widget signatures use only these DTOs.
class PlanSummary {
  const PlanSummary({
    required this.id,
    required this.name,
    required this.position,
  });

  /// Maps a drift row to the UI-facing representation.
  factory PlanSummary.fromRow(Plan row) => PlanSummary(
        id: row.id,
        name: row.name,
        position: row.position,
      );

  /// UUIDv4 primary key; sessions reference plans by this id.
  final String id;

  /// Required, non-empty name; duplicates are allowed for now.
  final String name;

  /// Explicit ordering for the carousel (ADR-0002 rule 1).
  final int position;
}
