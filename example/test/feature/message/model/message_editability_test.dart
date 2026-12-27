/// Which messages the host lets the user edit: by what the message is, and by
/// the chat's rights, which in the demo let every message be edited. A sticker or a GIF has no text to edit (no edit action is
/// offered on one); text, a custom emoji and unknown content do.
///
/// **Seam:** [MessageEditability], over a body and over a message.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_ui/chat_ui.dart' show MessageMenuDelivery;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show MediaItemFixtures;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/seed_capabilities.dart';

ChatMessage$User _message(String content) => ChatMessage$User(
  id: 1,
  sender: 'me',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: content,
);

// The demo's own chat: every message may be edited.
bool _canEdit(
  IChatMessage message, {
  MessageMenuDelivery delivery = MessageMenuDelivery.sent,
  ChatCapabilities? chat,
}) => MessageEditability.canEdit(
  message,
  chat: chat ?? SeedCapabilities.of(ChatServerRights.member, DateTime(2026)),
  policy: MessageEditPolicy.android,
  now: DateTime(2026, 12, 24),
  isOwn: false,
  describe: BundledPacks.describe,
  delivery: delivery,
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
      expect(_canEdit(_message('hi')), isTrue);
      expect(
        _canEdit(_message(StickerMessageBody.of(VideoStickerPack.gifs.first))),
        isFalse,
      );
    });

    test('only a message the server has: one sending or failed has '
        'nothing to edit yet, from the selection bar as from the menu', () {
      final text = _message('hi');
      expect(_canEdit(text, delivery: MessageMenuDelivery.sent), isTrue);
      expect(_canEdit(text, delivery: MessageMenuDelivery.sending), isFalse);
      expect(_canEdit(text, delivery: MessageMenuDelivery.failed), isFalse);
    });

    test('by the chat, not by a rule of its own: an old message of someone '
        "else's opens here and not in a chat with the default rights", () {
      expect(_canEdit(_message('hi')), isTrue);
      expect(_canEdit(_message('hi'), chat: const ChatCapabilities()), isFalse);
    });

    test('leaves the rest to the chat: a system message is text', () {
      expect(
        _canEdit(
          ChatMessage$System(
            id: 2,
            sender: 'system',
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
            content: 'joined',
          ),
        ),
        isTrue,
      );
    });
  });

  group('MessageEditability.factsOf', () {
    EditableMessage factsOf(IChatMessage message, {MediaItem? item}) =>
        MessageEditability.factsOf(
          message,
          isOwn: true,
          item: item,
          describe: BundledPacks.describe,
        );

    MediaItem media(int id, MediaItemKind kind) => MediaItem(
      id: MediaItemId('$id'),
      kind: kind,
      descriptor: ContentDescriptor(key: ContentKey.document('m$id')),
    );

    ChatMessage$User carrying(List<MediaItem> items) => ChatMessage$User(
      id: 1,
      sender: 'me',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      content: '',
      isProtected: true,
      media: items,
    );

    test('text, sent when the message was made', () {
      expect(
        factsOf(_message('hi')),
        EditableMessage(content: EditableContent.text, sentAt: DateTime(2026)),
      );
    });

    test('one item: its kind, in no album', () {
      expect(
        factsOf(carrying([media(1, MediaItemKind.file)])),
        EditableMessage(
          content: EditableContent.file,
          sentAt: DateTime(2026),
          isProtected: true,
        ),
      );
    });

    test('several: the first, or the item named', () {
      final video = media(2, MediaItemKind.video);
      final album = carrying([media(1, MediaItemKind.photo), video]);
      expect(factsOf(album).content, EditableContent.photo);
      expect(factsOf(album).isInAlbum, isTrue);
      expect(factsOf(album, item: video).content, EditableContent.video);
    });
  });

  group('a photo opened once', () {
    final message = ChatMessage$User(
      id: 1,
      sender: 'me',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      content: '',
      media: [MediaItemFixtures.photo(lifetime: MediaLifetime.once)],
    );

    test('stays in the chat, whatever the server flags', () {
      expect(message.selfDestructs, isTrue);
      expect(message.staysInChat, isTrue);
      expect(_message('hello').staysInChat, isFalse);
    });

    test('gives its place to no other media', () {
      expect(
        MessageEditability.factsOf(
          message,
          isOwn: true,
          describe: BundledPacks.describe,
        ).selfDestructs,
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
        final photo = ChatMessage$User(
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
      final preview = ChatMessage$User(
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
