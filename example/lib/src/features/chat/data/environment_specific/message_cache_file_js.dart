import 'package:content_model/content_model.dart' show MessageCache;
import 'package:drift/wasm.dart';
import 'package:message_cache_drift/message_cache_drift.dart';

/// The web hook: the message cache in the browser's storage (OPFS where the
/// browser has it, IndexedDB otherwise), through drift's WebAssembly build
/// of SQLite and its worker, the two files the app serves from
/// `web/vendor/drift/` (`tool/fetch_drift_web_assets.sh`). [directory] is
/// not used: the web has no folders.
///
/// Null when the files cannot be loaded, or the browser can keep the
/// database only in memory: the web then reads every chat from the server.
/// [onUnavailable] hears why, for the startup log.
Future<MessageCache?> $openMessageCache({
  String? directory,
  MessageCacheDropped? onDropped,
  void Function(Object reason, StackTrace? stackTrace)? onUnavailable,
}) async {
  final WasmDatabaseResult result;
  try {
    result = await WasmDatabase.open(
      databaseName: 'message_cache',
      sqlite3Uri: Uri.parse('vendor/drift/sqlite3.wasm'),
      driftWorkerUri: Uri.parse('vendor/drift/drift_worker.js'),
    );
  } on Object catch (error, stackTrace) {
    onUnavailable?.call(
      'web/vendor/drift/sqlite3.wasm or drift_worker.js did not load: $error',
      stackTrace,
    );
    return null;
  }
  if (result.chosenImplementation == WasmStorageImplementation.inMemory) {
    onUnavailable?.call(
      'the browser keeps no database (missing: '
      '${result.missingFeatures.map((f) => f.name).join(', ')})',
      null,
    );
    await result.resolvedExecutor.close();
    return null;
  }
  return DriftMessageCache(result.resolvedExecutor, onDropped: onDropped);
}
