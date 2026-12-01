import 'dart:io';

import 'package:content_model/content_model.dart' show MessageCache;
import 'package:drift/native.dart';
import 'package:message_cache_drift/message_cache_drift.dart';

/// The VM hook: the message cache in `messages.sqlite` under [directory],
/// opened on a background isolate so its queries stay off the UI thread.
/// [onDropped] hears of a database dropped for a migration.
///
/// Opens lazily: the file is made or migrated on the first query, and a
/// failure then fails that query, which the source reports and goes on
/// without.
Future<MessageCache?> $openMessageCache(
  String directory, {
  MessageCacheDropped? onDropped,
}) async {
  await Directory(directory).create(recursive: true);
  return DriftMessageCache(
    NativeDatabase.createInBackground(
      File('$directory${Platform.pathSeparator}messages.sqlite'),
    ),
    onDropped: onDropped,
  );
}
