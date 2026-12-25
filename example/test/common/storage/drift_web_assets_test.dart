import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';

/// The web opens the message cache through two files the app ships
/// (`web/vendor/drift/`); a missing or mismatched one leaves the web
/// without a cache, which nothing on a VM would notice. These checks fail
/// first.
void main() {
  final script = File('tool/fetch_drift_web_assets.sh').readAsStringSync();
  String pin(String name) =>
      RegExp('^$name=(.+)\$', multiLine: true).firstMatch(script)?.group(1) ??
      (throw StateError('$name is not pinned in the fetch script'));
  String locked(String package) {
    final lock = File('../pubspec.lock').readAsStringSync();
    final entry = RegExp(
      '^  $package:\\n(?:    .*\\n)*?    version: "([^"]+)"',
      multiLine: true,
    ).firstMatch(lock);
    return entry?.group(1) ?? (throw StateError('$package is not locked'));
  }

  for (final (file, checksum) in [
    ('drift_worker.js', 'DRIFT_WORKER_SHA256'),
    ('sqlite3.wasm', 'SQLITE3_WASM_SHA256'),
  ]) {
    test('web/vendor/drift/$file is shipped as pinned', () {
      final shipped = File('web/vendor/drift/$file');
      expect(
        shipped.existsSync(),
        isTrue,
        reason: 'run tool/fetch_drift_web_assets.sh',
      );
      expect(
        sha256.convert(shipped.readAsBytesSync()).toString(),
        pin(checksum),
        reason: 'run tool/fetch_drift_web_assets.sh',
      );
    });
  }

  test('the pins match the packages the app compiles against', () {
    expect(pin('DRIFT_VERSION'), locked('drift'));
    expect(pin('SQLITE3_VERSION'), locked('sqlite3'));
  });
}
