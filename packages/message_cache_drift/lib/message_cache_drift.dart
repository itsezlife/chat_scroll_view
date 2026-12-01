/// The drift-backed `MessageCache` of `content_model`: the device's copy of
/// the chats' messages in SQLite tables a host's own database includes
/// (`message_cache.drift`), on native platforms and on the web.
library;

export 'src/drift_message_cache.dart';
export 'src/message_cache_migration.dart';
