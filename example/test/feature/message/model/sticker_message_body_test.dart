/// The body of the message a picked sticker or GIF is sent as.
///
/// **Seam:** [StickerMessageBody], read back through the same rules the chat
/// uses to show it (`EmojiOnlyText`).
library;

import 'package:chat_scroll_view_example/src/feature/message/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/video_sticker_pack.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/markdown.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('is the lone document the showcase sends: its emoji as the alt, and '
      'the key', () {
    final sticker = LottieStickerPack.stickers.first;

    expect(sticker.descriptor.emoji, isNotNull);
    expect(
      StickerMessageBody.of(sticker),
      '![${sticker.descriptor.emoji}](${sticker.key.encoded})',
    );
  });

  test(
    'reads back as emoji-only with the one document, so it is a sticker',
    () {
      for (final item in VideoStickerPack.items) {
        final emojiOnly = EmojiOnlyText.of(
          RichTextMarkdown.decode(StickerMessageBody.of(item)),
        );

        expect(emojiOnly?.items.single.key, item.key, reason: item.name);
      }
    },
  );

  test('is made for the key of a bundled sticker or gif, and for no other', () {
    final item = VideoStickerPack.clips.first;

    expect(
      StickerMessageBody.ofKey(item.key, describe: BundledPacks.describe),
      StickerMessageBody.of(item),
    );
    expect(
      StickerMessageBody.ofKey(
        const ContentKey.document('nope'),
        describe: BundledPacks.describe,
      ),
      isNull,
    );
    expect(
      StickerMessageBody.ofKey(
        const ContentKey.unicode('\u{1F44D}'),
        describe: BundledPacks.describe,
      ),
      isNull,
    );
  });

  test('is not made for a custom emoji: that is inserted as text', () {
    final emoji = BundledPacks.descriptors.firstWhere(
      (d) => d.semanticKind == SemanticKind.customEmoji,
    );

    expect(
      StickerMessageBody.ofKey(emoji.key, describe: BundledPacks.describe),
      isNull,
    );
  });

  group('for content the host describes itself', () {
    const key = ContentKey.document('giphy:abc');
    ContentDescriptor? describe(ContentKey k) => k == key
        ? const ContentDescriptor(
            key: key,
            semanticKind: SemanticKind.gif,
            mediaForm: MediaForm.video,
            spokenName: 'cat [typing]\nGIF',
          )
        : null;

    test('is the lone document with the descriptor name as alt text', () {
      final body = StickerMessageBody.ofKey(key, describe: describe);

      expect(body, '![cat typing GIF](document:giphy:abc)');
      final emojiOnly = EmojiOnlyText.of(RichTextMarkdown.decode(body!));
      expect(emojiOnly?.items.single.key, key);
    });

    test('is not made for a key the host does not describe', () {
      expect(
        StickerMessageBody.ofKey(
          const ContentKey.document('giphy:zzz'),
          describe: describe,
        ),
        isNull,
      );
    });
  });

  group('keyOf', () {
    test('reads back the key of a body it made', () {
      const key = ContentKey.document('giphy:abc');
      expect(
        StickerMessageBody.keyOf('![cat typing GIF](document:giphy:abc)'),
        key,
      );
    });

    test('is null for text, or a document among other text', () {
      expect(StickerMessageBody.keyOf('hello'), isNull);
      expect(StickerMessageBody.keyOf('hi ![a](document:1)'), isNull);
    });
  });
}
