import 'package:drift/drift.dart';
import 'package:message_cache_drift/src/message_cache_tables.drift.dart';

/// The message cache's tables in whichever database included
/// `message_cache.drift`: the typed handles `DriftMessageCache` queries
/// through.
@DriftAccessor(include: {'package:message_cache_drift/message_cache.drift'})
final class MessageCacheTables extends DatabaseAccessor<GeneratedDatabase>
    with $MessageCacheTablesMixin {
  /// The tables of [attachedDatabase].
  MessageCacheTables(super.attachedDatabase);
}
