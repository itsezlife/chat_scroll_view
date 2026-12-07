import 'package:account_cache_drift/src/account_cache_tables.drift.dart';
import 'package:drift/drift.dart';

/// The account cache's tables in whichever database included
/// `account_cache.drift`: the typed handles `DriftMessageCache`
/// and `DriftSyncStore` query through.
@DriftAccessor(include: {'package:account_cache_drift/account_cache.drift'})
final class AccountCacheTables extends DatabaseAccessor<GeneratedDatabase>
    with $AccountCacheTablesMixin {
  /// The tables of [attachedDatabase].
  AccountCacheTables(super.attachedDatabase);
}
