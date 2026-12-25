/// Which messages the host lets the user edit: by what the message is, not by
/// who sent it. A sticker or a GIF has no text to edit (no edit action is
/// offered on one); text, a custom emoji and unknown content do.
///
/// **Seam:** [MessageEditability], over a body and over a message.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/video_sticker_pack.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

UserChatMessage _message(String content) => UserChatMessage(
  id: 1,
  sender: 'me',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: content,
);

void main() {
  group('MessageEditability.canEditBody', () {
    test('lets text be edited', () {
      expect(
        MessageEditability.canEditBody(
          'hello **world**',
          describe: BundledPacks.describe,
        ),
        isTrue,
      );
    });

    test('lets a custom emoji alone be edited: it is text with an emoji', () {
      final emoji = AnimatedEmojiPack.emoji.first;
      expect(
        MessageEditability.canEditBody(
          '![${emoji.sequence}](${emoji.key.encoded})',
          describe: BundledPacks.describe,
        ),
        isTrue,
      );
    });

    test('forbids editing a sticker of each bundled pack', () {
      for (final sticker in [
        ...LottieStickerPack.stickers,
        ...StaticStickerPack.stickers,
        ...VideoStickerPack.stickers,
      ]) {
        expect(
          MessageEditability.canEditBody(
            StickerMessageBody.of(sticker),
            describe: BundledPacks.describe,
          ),
          isFalse,
          reason: sticker.key.encoded,
        );
      }
    });

    test('goes by what the app knows of a document, whichever server sent '
        'it', () {
      const key = ContentKey.document('other-server:clip');
      const body = '![clip](document:other-server:clip)';
      expect(MessageEditability.canEditBody(body, describe: (_) => null), true);
      expect(
        MessageEditability.canEditBody(
          body,
          describe: (asked) => asked == key
              ? const ContentDescriptor(
                  key: key,
                  semanticKind: SemanticKind.gif,
                )
              : null,
        ),
        isFalse,
      );
    });

    test('forbids editing an MP4 clip or a GIF sent as a message', () {
      for (final gif in [...VideoStickerPack.clips, ...VideoStickerPack.gifs]) {
        expect(
          MessageEditability.canEditBody(
            StickerMessageBody.of(gif),
            describe: BundledPacks.describe,
          ),
          isFalse,
          reason: gif.key.encoded,
        );
      }
    });

    test('lets a document nobody described be edited', () {
      expect(
        MessageEditability.canEditBody(
          '![?](document:missing-1)',
          describe: BundledPacks.describe,
        ),
        isTrue,
      );
    });

    test('lets a sticker with words around it be edited as text', () {
      final sticker = LottieStickerPack.stickers.first;
      expect(
        MessageEditability.canEditBody(
          'look ${StickerMessageBody.of(sticker)}',
          describe: BundledPacks.describe,
        ),
        isTrue,
      );
    });
  });

  group('MessageEditability.canEdit', () {
    test('follows the body of a user message', () {
      expect(
        MessageEditability.canEdit(
          _message('hi'),
          describe: BundledPacks.describe,
        ),
        isTrue,
      );
      expect(
        MessageEditability.canEdit(
          _message(StickerMessageBody.of(VideoStickerPack.gifs.first)),
          describe: BundledPacks.describe,
        ),
        isFalse,
      );
    });

    test('only a message the server has: one sending or failed has '
        'nothing to edit yet, from the selection bar as from the menu', () {
      final text = _message('hi');
      expect(
        MessageEditability.canEdit(
          text,
          delivery: MessageMenuDelivery.sent,
          describe: BundledPacks.describe,
        ),
        isTrue,
      );
      expect(
        MessageEditability.canEdit(
          text,
          delivery: MessageMenuDelivery.sending,
          describe: BundledPacks.describe,
        ),
        isFalse,
      );
      expect(
        MessageEditability.canEdit(
          text,
          delivery: MessageMenuDelivery.failed,
          describe: BundledPacks.describe,
        ),
        isFalse,
      );
    });

    test('leaves the rest to the chat: a system message is text', () {
      expect(
        MessageEditability.canEdit(
          SystemChatMessage(
            id: 2,
            sender: 'system',
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
            content: 'joined',
          ),
          describe: BundledPacks.describe,
        ),
        isTrue,
      );
    });
  });

  group('a sent Giphy GIF or corpus sticker', () {
    test('cannot be edited, though no bundled pack describes it', () {
      expect(
        MessageEditability.canEditBody(
          '![cat](document:giphy:abc123)',
          describe: BundledPacks.describe,
        ),
        isFalse,
      );
      expect(
        MessageEditability.canEditBody(
          '![duck 3](document:corpus:duck:3)',
          describe: BundledPacks.describe,
        ),
        isFalse,
      );
    });
  });

  group('MessageEditability.editsCaption', () {
    test(
      'a message with media items edits a caption, which may be cleared',
      () {
        final photo = UserChatMessage(
          id: 1,
          sender: 'me',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          content: 'a caption',
          media: [
            MediaItem(
              id: const MediaItemId('p1'),
              descriptor: const ContentDescriptor(
                key: ContentKey.document('p1'),
                mediaForm: MediaForm.still,
              ),
            ),
          ],
        );
        expect(MessageEditability.editsCaption(photo), isTrue);
      },
    );

    test('text alone, a link preview included, keeps some text', () {
      expect(MessageEditability.editsCaption(_message('hello')), isFalse);
      final preview = UserChatMessage(
        id: 1,
        sender: 'me',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        content: 'https://example.com',
        hasMedia: true,
      );
      expect(MessageEditability.editsCaption(preview), isFalse);
    });
  });
}
