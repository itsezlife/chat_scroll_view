/// The seed of a Supabase project's content library is the app's fixtures: a
/// pack changed here is seeded as it is now.
///
/// To write the files again:
///
/// ```sh
/// UPDATE_LIBRARY_SEED=1 flutter test test/backend/supabase/library_seed_test.dart
/// ```
///
/// **Seam:** the committed files of `supabase/seeds/`. The rows themselves are
/// run by `supabase/tests/local/run.sh --seed`.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/library_seed.dart';

void main() {
  const seeds = 'supabase/seeds';
  final update = Platform.environment.containsKey('UPDATE_LIBRARY_SEED');

  for (final (name, content) in [
    ('content_library.sql', LibrarySeed.sql),
    ('content_library_files.tsv', LibrarySeed.files),
  ]) {
    test('$name is the fixtures', () {
      final file = File('$seeds/$name');
      if (update) file.writeAsStringSync(content);
      expect(file.existsSync(), isTrue, reason: 'never written');
      expect(
        file.readAsStringSync() == content,
        isTrue,
        reason: '$name is behind the fixtures: write it again',
      );
    });
  }

  test('every file to upload is in the bundle, as long as its item says', () {
    for (final item in BundledPacks.items) {
      expect(
        File(item.assetPath).lengthSync(),
        item.descriptor.byteSize,
        reason: item.assetPath,
      );
    }
  });
}
