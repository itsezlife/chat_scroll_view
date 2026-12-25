/// Who imports whom among the backend, the features and what they share.
///
/// | From | May import |
/// | --- | --- |
/// | `common/` | `common/` |
/// | `backend/` | `common/`, `backend/` |
/// | `feature/` | both, no server's own code |
///
/// A feature reads the seams of `backend/backend.dart` and never the server
/// behind them; only the initialization, which builds one, and the lab,
/// which drives the in-process one, may import `backend/fake/` or
/// `backend/supabase/`.
///
/// **Seam:** the import lines of `lib/src/`.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The imports still owed, each with the ticket that takes it out. The list
/// may only shrink: a new import fails the test, and so does an entry whose
/// import is gone.
const Map<(String file, String import), String> _owed = {};

void main() {
  for (final (from, never) in const [
    ('common', ['feature', 'backend']),
    ('backend', ['feature']),
  ]) {
    test('$from/ imports nothing of ${never.join(' or ')}/', () {
      final folder = Directory('lib/src/$from');
      expect(folder.existsSync(), isTrue, reason: 'run from the package root');
      final barred = RegExp(
        "^(?:import|export) +'package:chat_scroll_view_example/src/"
        "(?:${never.join('|')})/.*",
        multiLine: true,
      );
      expect(
        [
          for (final entry in folder.listSync(recursive: true))
            if (entry is File && entry.path.endsWith('.dart'))
              for (final line in barred.allMatches(entry.readAsStringSync()))
                '${entry.path}: ${line.group(0)}',
        ],
        isEmpty,
        reason: 'what they share is in common/, or beside the seam in backend/',
      );
    });
  }

  test('no feature imports a server but the ones still owed', () {
    final features = Directory('lib/src/feature');
    expect(features.existsSync(), isTrue, reason: 'run from the package root');
    final server = RegExp(
      r'''^(?:import|export)\s+'[^']*backend/((?:fake|supabase)/[^']+)''',
      multiLine: true,
    );
    final found = <(String, String)>{};
    for (final entry in features.listSync(recursive: true)) {
      if (entry is! File || !entry.path.endsWith('.dart')) continue;
      final file = entry.uri.pathSegments
          .skipWhile((segment) => segment != 'feature')
          .skip(1)
          .join('/');
      if (file.startsWith('initialization/') || file.startsWith('lab/')) {
        continue;
      }
      for (final match in server.allMatches(entry.readAsStringSync())) {
        found.add((file, match.group(1)!));
      }
    }

    expect(
      found.difference(_owed.keys.toSet()),
      isEmpty,
      reason:
          'a feature takes the member of AccountBackend it needs, not the '
          'server behind it',
    );
    expect(
      _owed.keys.toSet().difference(found),
      isEmpty,
      reason: 'gone from the code: take the entry off the list',
    );
  });

  test('the initialization builds no fixture and imports no screen', () {
    final steps = File(
      'lib/src/feature/initialization/data/initialize_dependencies.dart',
    ).readAsStringSync();
    expect(
      RegExp(
        r'''^import\s+'[^']*(?:/widget/|backend/fake/fixtures/).*$''',
        multiLine: true,
      ).allMatches(steps).map((match) => match.group(0)),
      isEmpty,
      reason: 'a feature composes itself in its own data/',
    );
  });
}
