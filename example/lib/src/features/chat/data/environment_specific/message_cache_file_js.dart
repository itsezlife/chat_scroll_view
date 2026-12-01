import 'package:content_model/content_model.dart' show MessageCache;
import 'package:message_cache_drift/message_cache_drift.dart'
    show MessageCacheDropped;

/// The web hook: no message cache yet. drift opens SQLite on the web through
/// its WebAssembly build and a worker, two files the app does not ship yet;
/// until it does, the web reads every chat from the server.
Future<MessageCache?> $openMessageCache(
  String directory, {
  MessageCacheDropped? onDropped,
}) async => null;
