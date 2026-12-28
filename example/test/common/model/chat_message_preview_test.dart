/// The host's one way from a message to its chat list preview: a sticker
/// named by its pack's emoji, media with captions, words with their inline
/// styles.
///
/// **Seam:** `ChatMessagePreview` over the bundled packs' describe.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message_preview.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_account.dart';

void main() {
  test('a sent sticker is named by its emoji, with no thumb', () {
    final heart = LottieStickerPack.stickers[2];
    final preview = ChatMessagePreview.ofBody(
      StickerMessageBody.of(heart),
      describe: BundledPacks.describe,
    );
    expect(preview.kind, MessagePreviewKind.sticker);
    expect(preview.emoji, heart.descriptor.emoji);
    expect(preview.thumbs, isEmpty);
  });

  test('words keep their inline styles and read as one line', () {
    final preview = ChatMessagePreview.ofBody(
      '**bold**\n\nand ||hidden||',
      describe: BundledPacks.describe,
    );
    expect(preview.kind, MessagePreviewKind.text);
    expect(preview.text.plain, 'bold and hidden');
    expect(
      [for (final entity in preview.text.entities) entity.kind],
      [EntityKind.bold, EntityKind.spoiler],
    );
  });

  test('a captioned photo message: the photo kind, its caption, a thumb', () {
    final shipped = SeedMediaMessages.all[1].toMessage(
      id: 1,
      sender: TestAccount.alice,
      time: DateTime.utc(2026),
    );
    final preview = ChatMessagePreview.of(
      shipped,
      describe: BundledPacks.describe,
    );
    expect(preview.kind, MessagePreviewKind.photo);
    expect(preview.text.plain, 'The tower at noon, caption below.');
    expect(preview.thumbs, hasLength(1));
  });

  test('a system message is a service line', () {
    final preview = ChatMessagePreview.of(
      ChatMessage$System(
        id: 1,
        sender: '',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        content: 'Ann joined',
      ),
      describe: BundledPacks.describe,
    );
    expect(preview.kind, MessagePreviewKind.service);
  });

  test("a message of several files reads as its first file's name, and "
      'its thumb carries the descriptor the row draws from', () {
    final files = ChatMessage$User(
      id: 2,
      sender: 'Ann',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      content: '',
      media: [
        for (final (index, name) in ['report.pdf', 'notes.txt'].indexed)
          MediaItem(
            id: MediaItemId('2.$index'),
            kind: MediaItemKind.file,
            descriptor: ContentDescriptor(
              key: ContentKey.document('file:$index'),
              fileName: name,
            ),
          ),
      ],
    );
    final preview = ChatMessagePreview.of(
      files,
      describe: BundledPacks.describe,
    );
    expect(preview.kind, MessagePreviewKind.file);
    expect(preview.count, 2);
    expect(preview.fileName, 'report.pdf');

    final photo = ChatMessagePreview.of(
      SeedMediaMessages.all[1].toMessage(
        id: 1,
        sender: TestAccount.alice,
        time: DateTime.utc(2026),
      ),
      describe: BundledPacks.describe,
    );
    expect(photo.thumbs.single.descriptor?.preview, isNotNull);
  });
}
