/// Who imports whom among the backend, the features and what they share, and
/// who may name the server's starting data.
///
/// | From | May import |
/// | --- | --- |
/// | `common/` | `common/` |
/// | `backend/` | `common/`, `backend/` without its servers |
/// | `backend/supabase/` | both, not `backend/fake/` |
/// | `backend/fake/` | both, not `backend/supabase/`; the seed only in the server's own files |
/// | `feature/` | `common/`, `backend/` without its servers |
/// | `feature/initialization/` | that, and what [_building] lists |
/// | `feature/lab/` | that, and the in-process server without its seed |
///
/// A feature reads the seams of `backend/backend.dart` and never the server
/// behind them. The seed (`backend/fake/fixtures/`, `chat_server_seed.dart`
/// and the chats' starting histories) is the server's database: whoever wants
/// what is in it asks the server.
///
/// **Seam:** the import lines of `lib/src/`, and the names of the seed's types
/// outside its comments. How a file decodes what it is given is not read.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What the initialization imports of a server, to build the one the build
/// names. The list may only shrink: a new import fails the test, and so does
/// an entry whose import is gone.
const Set<(String file, String import)> _building = {
  // The type of the server it starts, and the default that names which.
  ('data/initialization_environment.dart', 'fake/chat_server.dart'),
  (
    'data/initialization_environment.dart',
    'fake/fixtures/bundled_account.dart',
  ),
  ('data/initialization_environment.dart', 'supabase/supabase_project.dart'),
  ('data/initialize_dependencies.dart', 'fake/account_backend.dart'),
  // Over Supabase too: that backend has no uploads of its own.
  ('data/initialize_dependencies.dart', 'fake/upload_transport.dart'),
  (
    'data/initialize_dependencies.dart',
    'supabase/account_backend_supabase.dart',
  ),
};

/// The seed's files beside `fixtures/`: what a server starts with.
const Set<String> _seedFiles = {
  'chat_server_seed.dart',
  'chat_seed.dart',
  'chat_seeds.dart',
  'seed_histories.dart',
};

void main() {
  for (final (from, never) in const [
    ('common', ['feature', 'backend']),
    ('backend', ['feature']),
  ]) {
    test('$from/ imports nothing of ${never.join(' or ')}/', () {
      expect(
        [
          for (final (file, import) in _Sources.importsOf(from))
            if (never.any((folder) => import.startsWith('$folder/')))
              '$file: $import',
        ],
        isEmpty,
        reason: 'what they share is in common/, or beside the seam in backend/',
      );
    });
  }

  test('no server imports the other, and the seams import neither', () {
    expect(
      [
        for (final (file, import) in _Sources.importsOf('backend'))
          for (final server in const ['fake', 'supabase'])
            if (import.startsWith('backend/$server/') &&
                !file.startsWith('$server/'))
              '$file: $import',
      ],
      isEmpty,
      reason: 'a seam is what both servers answer, and each answers alone',
    );
  });

  test('no feature imports a server', () {
    expect(
      [
        for (final (file, import) in _Sources.serverImports())
          if (!file.startsWith('initialization/') && !file.startsWith('lab/'))
            '$file: $import',
      ],
      isEmpty,
      reason:
          'a feature takes the member of AccountBackend it needs, not the '
          'server behind it',
    );
  });

  test('the initialization imports of a server what builds one', () {
    final found = {
      for (final (file, import) in _Sources.serverImports())
        if (file.startsWith('initialization/'))
          (file.substring('initialization/'.length), import),
    };
    expect(
      found.difference(_building),
      isEmpty,
      reason: 'a step takes what it needs from the backend it was given',
    );
    expect(
      _building.difference(found),
      isEmpty,
      reason: 'gone from the code: take the entry off the list',
    );
  });

  test('the lab drives the server and never reads its seed', () {
    expect(
      [
        for (final (file, import) in _Sources.serverImports())
          if (file.startsWith('lab/') && _Sources.isSeed(import))
            '$file: $import',
      ],
      isEmpty,
      reason: 'the lab asks the running server, as the app does',
    );
  });

  test('only the server and its fixtures import the seed', () {
    expect(
      [
        for (final (file, import) in _Sources.importsOf('backend'))
          if (file.startsWith('fake/') &&
              import.startsWith('backend/') &&
              _Sources.isSeed(import.substring('backend/'.length)))
            if (switch (file.substring('fake/'.length)) {
              final name when name.startsWith('fixtures/') => false,
              // The server's own files take the seed's shapes, never the
              // fixtures that fill them.
              final name
                  when name.startsWith('chat_server') ||
                      _seedFiles.contains(name) =>
                import.startsWith('backend/fake/fixtures/'),
              _ => true,
            })
              '$file: $import',
      ],
      isEmpty,
      reason: 'a handler of the server answers with what the seed holds',
    );
  });

  test('nobody else names a type of the seed', () {
    final names = _Sources.seedTypes();
    expect(
      names,
      containsAll(['AccountSeed', 'SeedPerson', 'BundledPacks']),
      reason: 'the seed is where this test reads its names from',
    );
    final word = RegExp(
      r'(?<![\w$])(?:'
      '${names.map(RegExp.escape).join('|')})'
      r'(?![\w$])',
    );
    expect(
      [
        for (final folder in const ['common', 'backend', 'feature'])
          for (final (file, source) in _Sources.of(folder))
            if (folder != 'backend' || !file.startsWith('fake/'))
              for (final match in word.allMatches(_Sources.code(source)))
                // The one name the default server is started by.
                if ((file, match.group(0)) !=
                    (
                      'initialization/data/initialization_environment.dart',
                      'BundledAccount',
                    ))
                  '$folder/$file: ${match.group(0)}',
      ],
      isEmpty,
      reason: 'people, chats, packs and media come through the backend',
    );
  });

  test('the initialization imports no screen', () {
    expect(
      [
        for (final (file, import) in _Sources.importsOf('feature'))
          if (file == 'initialization/data/initialize_dependencies.dart' &&
              import.contains('/widget/'))
            import,
      ],
      isEmpty,
      reason: 'a feature composes itself in its own data/',
    );
  });
}

/// The example's sources as the rules read them.
abstract final class _Sources {
  static final RegExp _import = RegExp(
    r"""^(?:import|export)\s+'package:chat_scroll_view_example/src/([^']+)'""",
    multiLine: true,
  );
  static final RegExp _relative = RegExp(
    r"""^(?:import|export)\s+'(?!dart:|package:)([^']+)'""",
    multiLine: true,
  );
  // A conditional import's second file.
  static final RegExp _conditional = RegExp(
    r"""^\s+if \([^)]*\)\s+'package:chat_scroll_view_example/src/([^']+)'""",
    multiLine: true,
  );
  static final RegExp _type = RegExp(
    '^(?:(?:abstract|final|sealed|base|interface|mixin) )*'
    r'(?:class|enum|mixin|typedef|extension type(?: const)?) ([\w$]+)',
    multiLine: true,
  );

  /// The Dart files under `lib/src/[folder]`, by their path in it.
  static Iterable<(String file, String source)> of(String folder) sync* {
    final root = Directory('lib/src/$folder');
    expect(root.existsSync(), isTrue, reason: 'run from the package root');
    for (final entry in root.listSync(recursive: true)) {
      if (entry is! File || !entry.path.endsWith('.dart')) continue;
      yield (
        entry.uri.pathSegments.join('/').split('lib/src/$folder/').last,
        entry.readAsStringSync(),
      );
    }
  }

  /// What the files of [folder] import of the example, as paths in
  /// `lib/src/`.
  static Iterable<(String file, String import)> importsOf(String folder) sync* {
    for (final (file, source) in of(folder)) {
      for (final match in _import.allMatches(source)) {
        yield (file, match.group(1)!);
      }
      for (final match in _conditional.allMatches(source)) {
        yield (file, match.group(1)!);
      }
      final here = Uri.parse('$folder/$file');
      for (final match in _relative.allMatches(source)) {
        yield (file, here.resolve(match.group(1)!).path);
      }
    }
  }

  /// What the features import of a server, as paths in `backend/`.
  static Iterable<(String file, String import)> serverImports() => [
    for (final (file, import) in importsOf('feature'))
      if (import.startsWith('backend/fake/') ||
          import.startsWith('backend/supabase/'))
        (file, import.substring('backend/'.length)),
  ];

  /// Whether [import], a path in `backend/`, is the server's starting data.
  static bool isSeed(String import) =>
      import.startsWith('fake/fixtures/') ||
      _seedFiles.any((file) => import == 'fake/$file');

  /// The public types the seed's files declare.
  static Set<String> seedTypes() => {
    for (final (file, source) in of('backend'))
      if (isSeed(file))
        for (final match in _type.allMatches(source))
          ...{match.group(1)!}.where((name) => !name.startsWith('_')),
  };

  /// [source] without its comments.
  static String code(String source) =>
      source.replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '');
}
