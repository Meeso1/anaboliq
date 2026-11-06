import 'package:anaboliq/data/database.dart';
import 'package:drift/native.dart';

/// Opens a fresh in-memory database for a test. `NativeDatabase.memory()`
/// works on the Linux host with plain `flutter test` — no device needed
/// (ADR-0001).
AppDatabase createTestDatabase() => AppDatabase.test(NativeDatabase.memory());
