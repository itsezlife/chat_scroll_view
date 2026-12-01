import 'package:chat_scroll_view_example/src/common/database/database.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    verifier = SchemaVerifier(GeneratedHelper());
  });
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  test('the database made anew is the snapshot of its version', () async {
    final schema = await verifier.schemaAt(1);
    final database = Database.connect(schema.newConnection());
    addTearDown(database.close);

    await verifier.migrateAndValidate(database, database.schemaVersion);
  });

  group('every older schema migrates to every newer one', () {
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      for (final toVersion in versions.skip(i + 1)) {
        test('$fromVersion to $toVersion', () async {
          final schema = await verifier.schemaAt(fromVersion);
          final database = Database.connect(schema.newConnection());
          addTearDown(database.close);
          await verifier.migrateAndValidate(database, toVersion);
        });
      }
    }
  });

  test('the latest snapshot is this build\'s version', () {
    final database = Database.memory();
    addTearDown(database.close);

    expect(GeneratedHelper.versions.last, database.schemaVersion);
  });
}
