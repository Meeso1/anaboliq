import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// How the sets of an exercise are tracked/trained (domain-glossary.md).
enum TrackingKind { repsWeight, time, distance }

/// Immutable, reusable exercise definition ("Bench press", …).
///
/// Exercises are never edited in place — any change is copy-based (a new
/// exercise is created). Removing one from the library is a soft delete
/// ([Exercises.deletedAt]) that only hides it from pickers; plans and sessions
/// keep referencing it (domain-glossary.md, ADR-0002).
@DataClassName('Exercise')
class Exercises extends Table {
  @override
  Set<Column> get primaryKey => {id};

  /// UUIDv4 primary key (ADR-0002 rule 1).
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  IntColumn get trackingKind => intEnum<TrackingKind>()();
  TextColumn get muscleArea => text().nullable()();
  IntColumn get color => integer().nullable()();

  /// Soft delete marker; epoch milliseconds since Unix epoch, `null` while
  /// the exercise is not deleted (glossary soft-delete default).
  IntColumn get deletedAt => integer().nullable()();
}
