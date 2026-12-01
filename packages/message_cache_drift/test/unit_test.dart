/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:test/test.dart';

import 'drift_message_cache_test.dart' as drift_message_cache_test;
import 'message_cache_migration_test.dart' as message_cache_migration_test;

void main() {
  group('drift_message_cache_test.dart', drift_message_cache_test.main);
  group('message_cache_migration_test.dart', message_cache_migration_test.main);
}
