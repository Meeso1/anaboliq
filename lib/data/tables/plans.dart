import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// A named, ordered collection of planned exercises — a standalone routine
/// ("loose" plans: no days/splits/programs; domain-glossary.md).
///
/// Plans are editable (rename, reorder) and removed via soft delete.
@DataClassName('Plan')
class Plans extends Table {
  @override
  Set<Column> get primaryKey => {id};

  /// UUIDv4 primary key (ADR-0002 rule 1).
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  TextColumn get name => text()();

  /// Explicit ordering column; rewritten on reorder (ADR-0002 rule 1).
  IntColumn get position => integer()();

  /// Soft delete marker; epoch milliseconds since Unix epoch.
  IntColumn get deletedAt => integer().nullable()();
}
