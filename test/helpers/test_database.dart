import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:kairotasks/core/database/app_database.dart';

/// A fresh in-memory database per test.
AppDatabase testDatabase() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory());
}
