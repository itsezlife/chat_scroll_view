import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:l/l.dart';
import 'package:path_provider/path_provider.dart';

/// The VM hook: the app database's SQLite file [name]`.sqlite` at [path],
/// else in [$databaseDirectory], opened on a background isolate so its
/// queries stay off the UI thread; an in-memory database with
/// [memoryDatabase]. [dropDatabase] deletes the file first.
///
/// In a debug build, a hot restart leaves the previous run's background
/// isolate holding the file open; it is closed first, or the new run's
/// writes would race it.
Future<QueryExecutor> $createQueryExecutor(
  String name, {
  String? path,
  bool logStatements = false,
  bool dropDatabase = false,
  bool memoryDatabase = false,
}) async {
  if (kDebugMode) {
    try {
      await NativeDatabase.closeExistingInstances();
    } on Object catch (error, stackTrace) {
      l.w('The previous run\'s databases did not close: $error', stackTrace);
    }
  }
  if (memoryDatabase) {
    return NativeDatabase.memory(logStatements: logStatements);
  }
  final file = File(
    path ??
        '${await $databaseDirectory()}${Platform.pathSeparator}$name.sqlite',
  );
  if (dropDatabase) await $deleteDatabase(name, path: file.path);
  await file.parent.create(recursive: true);
  return NativeDatabase.createInBackground(file, logStatements: logStatements);
}

/// The VM hook: deletes the SQLite file at [path] ([name] is the web's), the
/// journal files beside it, and their folder when deleting them left it
/// empty; nothing when there is none. No connection to it may be open.
Future<void> $deleteDatabase(String name, {String? path}) async {
  if (path == null) return;
  var deleted = false;
  for (final suffix in const ['', '-journal', '-wal', '-shm']) {
    final part = File('$path$suffix');
    if (part.existsSync()) {
      await part.delete();
      deleted = true;
    }
  }
  final folder = File(path).parent;
  if (deleted && folder.listSync().isEmpty) await folder.delete();
}

/// The VM hook: the folder the app database is kept in, the platform's
/// application support folder: kept across launches (the platform does not
/// purge it under storage pressure, as it may the cache folder), backed up
/// with the app, and not shown to the user as documents are.
Future<String?> $databaseDirectory() async =>
    (await getApplicationSupportDirectory()).path;
