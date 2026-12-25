/// Who takes the app's whole container.
///
/// A feature takes the group it reads (`ChatDependencies`, `PanelContent`,
/// `Account`), so it can be lifted into another app without this one's
/// container. The initialization fills it and the app widget hands its groups
/// down; nothing else names it.
///
/// **Seam:** the code of `lib/`, its comments left out.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The files outside the initialization that may name the container, each with
/// the reason.
const Map<String, String> _takers = {
  'src/feature/app/widget/app.dart':
      'the app widget, which reads the container and hands each screen its '
      'group',
};

void main() {
  test('only the initialization and the app widget take the whole '
      'Dependencies', () {
    final lib = Directory('lib');
    expect(lib.existsSync(), isTrue, reason: 'run from the package root');
    final comment = RegExp(r'//.*$', multiLine: true);
    final container = RegExp(r'\b(?:Inherited)?Dependencies\b');
    final found = <String>{};
    for (final entry in lib.listSync(recursive: true)) {
      if (entry is! File || !entry.path.endsWith('.dart')) continue;
      final file = entry.uri.pathSegments
          .skipWhile((segment) => segment != 'lib')
          .skip(1)
          .join('/');
      if (file.startsWith('src/feature/initialization/')) continue;
      final code = entry.readAsStringSync().replaceAll(comment, '');
      if (container.hasMatch(code)) found.add(file);
    }

    expect(
      found.difference(_takers.keys.toSet()),
      isEmpty,
      reason: 'a feature takes its own group, not the container',
    );
    expect(
      _takers.keys.toSet().difference(found),
      isEmpty,
      reason: 'gone from the code: take the entry off the list',
    );
  });

  test('no field of Dependencies is nullable: what is off is a variant of its '
      'group', () {
    final code = File(
      'lib/src/feature/initialization/model/dependencies.dart',
    ).readAsStringSync();
    // A field, or a getter of the container, not a local or a parameter.
    final nullable = RegExp(
      r'^  (?:late )?(?:final )?[\w$<>, ]+\? (?:get )?\w+(?:;| =)',
      multiLine: true,
    );
    expect([for (final match in nullable.allMatches(code)) match[0]], isEmpty);
  });
}
