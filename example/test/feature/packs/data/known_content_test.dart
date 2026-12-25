/// What the app knows of a piece of content by its key.
///
/// **Seam:** `KnownContent`, asked by key and through the fetcher it gives
/// the asset pipeline.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/common/content/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the packs are known at once; a file beside them once it is added, '
      'described and with its place in the bundle', () {
    final known = KnownContent();
    final emoji = AnimatedEmojiPack.emoji.first;
    const photo = BundledPhotos.harbour;
    expect(known.itemOf(emoji.key), same(emoji));
    expect(known.describe(photo.key), isNull);
    expect(
      known.descriptors.map((descriptor) => descriptor.key),
      isNot(contains(photo.key)),
    );

    known.add(BundledPhotos.all);
    expect(known.itemOf(photo.key)?.assetPath, photo.assetPath);
    expect(known.describe(photo.key)?.byteSize, photo.byteSize);
    expect(
      known.descriptors.map((descriptor) => descriptor.key),
      containsAll([emoji.key, photo.key]),
    );
    expect(known.itemOf(emoji.key), same(emoji));
  });

  test('a key nothing here knows is described by nobody', () {
    expect(KnownContent().describe(const ContentKey.document('other')), isNull);
  });
}
