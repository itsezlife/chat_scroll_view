import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:l/l.dart';

// drift's WebAssembly build of SQLite and its worker, served from
// web/vendor/drift/ (tool/fetch_drift_web_assets.sh fetches them; a test pins
// their checksums).
final Uri _sqlite3Uri = Uri.parse('vendor/drift/sqlite3.wasm');
final Uri _driftWorkerUri = Uri.parse('vendor/drift/drift_worker.js');

/// The web hook: the app database [name] in the browser's storage (OPFS
/// where the browser has it, IndexedDB otherwise), through drift's
/// WebAssembly build of SQLite and its worker; in memory with
/// [memoryDatabase] or where the browser keeps nothing (the missing
/// features are logged). [path] is not used: the web has no files.
/// [dropDatabase] deletes the stored database first.
///
/// The executor is delayed: the files load on the first query, and a
/// failure to load them fails it.
Future<QueryExecutor> $createQueryExecutor(
  String name, {
  String? path,
  bool logStatements = false,
  bool dropDatabase = false,
  bool memoryDatabase = false,
}) async => DatabaseConnection.delayed(
  Future(() async {
    if (dropDatabase) await $deleteDatabase(name);
    if (memoryDatabase) {
      final probe = await WasmDatabase.probe(
        sqlite3Uri: _sqlite3Uri,
        driftWorkerUri: _driftWorkerUri,
      );
      return probe.open(WasmStorageImplementation.inMemory, name);
    }
    final result = await WasmDatabase.open(
      databaseName: name,
      sqlite3Uri: _sqlite3Uri,
      driftWorkerUri: _driftWorkerUri,
    );
    if (result.missingFeatures.isNotEmpty) {
      l.w(
        'The database "$name" uses ${result.chosenImplementation.name}: the '
        'browser lacks ${result.missingFeatures.map((f) => f.name).join(', ')}',
      );
    }
    return DatabaseConnection(result.resolvedExecutor);
  }),
);

/// The web hook: deletes the stored database [name] from every storage the
/// browser keeps it in; nothing when there is none. [path] is not used. No
/// connection to it may be open.
Future<void> $deleteDatabase(String name, {String? path}) async {
  final probe = await WasmDatabase.probe(
    sqlite3Uri: _sqlite3Uri,
    driftWorkerUri: _driftWorkerUri,
    databaseName: name,
  );
  for (final existing in probe.existingDatabases) {
    if (existing.$2 == name) await probe.deleteDatabase(existing);
  }
}

/// The web hook: no folders; the database is kept by name.
Future<String?> $databaseDirectory() async => null;
