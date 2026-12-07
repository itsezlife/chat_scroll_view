import 'package:drift/drift.dart';

import 'test_database.drift.dart';

/// A host's database made the way a host makes one: it includes
/// `account_cache.drift`, and a table of its own beside the cache's.
///
/// [schemaVersion] and [onUpgrade] stand in for the host's migrations.
@DriftDatabase(
  include: {
    'package:account_cache_drift/account_cache.drift',
    'message_extras.drift',
  },
)
final class TestDatabase extends $TestDatabase {
  TestDatabase(super.e, {this.schemaVersion = 1, this.onUpgrade});

  @override
  final int schemaVersion;

  final OnUpgrade? onUpgrade;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade:
        onUpgrade ??
        (m, from, to) => throw StateError('No step from $from to $to'),
  );
}
