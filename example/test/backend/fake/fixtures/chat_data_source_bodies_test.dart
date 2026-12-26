/// What the example's local sources do with a message body: detect once as a
/// message is materialised, and store a sent or edited body as the composer
/// made it.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/showcase_bodies.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';

void main() {
  group('GeneratedChatDataSource bodies', () {
    test('sendMessage stores the body it was given', () {
      final ds = GeneratedChatDataSource(messageCount: 0);
      addTearDown(ds.dispose);
      const sent = 'see [https://example.com](https://example.com) and @alice';

      final message = ds.sendMessage(sender: TestAccount.alice, content: sent);

      expect(message.content, sent);
    });

    test('editMessage stores the body it was given', () {
      final ds = GeneratedChatDataSource(messageCount: 0);
      addTearDown(ds.dispose);
      final sent = ds.sendMessage(sender: TestAccount.alice, content: 'plain');
      const edited = 'hi [@carol](username:carol)';

      ds.editMessage(sent, edited);

      expect(ds.getMessage(sent.id)?.text, edited);
    });
  });

  group('GeneratedChatDataSource showcase', () {
    late GeneratedChatDataSource ds;
    late List<ChatMessage$User> messages;

    setUp(() async {
      final count = ShowcaseBodies.all.length;
      ds = GeneratedChatDataSource(
        messageCount: count,
        style: GeneratedMessageStyle.showcase,
      );
      messages = [
        for (final message in await ds.fetchRange(fromId: 0, toId: count - 1))
          message as ChatMessage$User,
      ];
    });
    tearDown(() => ds.dispose());

    Iterable<EntityKind> kinds(ChatMessage$User message) =>
        ChatBodyMarkdown.decode(message.content).entities.map((e) => e.kind);

    test('serves each body in turn', () {
      expect(messages.map((message) => message.content), [
        for (final body in ShowcaseBodies.all) ChatBodyMarkdown.received(body),
      ]);
    });

    test('has custom emoji in the text, several to a line', () {
      final inline = kinds(messages[0]).whereType<EntityKind$InlineContent>();

      expect(inline, hasLength(3));
      expect(inline.every((kind) => kind.key is ContentKey$Document), isTrue);
      expect(messages[0].emojiOnly, isNull);
    });

    test('has a spoiler with an embed inside', () {
      final text = ChatBodyMarkdown.decode(messages[7].content);
      final spoiler = text.entities.singleWhere(
        (e) => e.kind == EntityKind.spoiler,
      );
      final embed = text.entities.singleWhere(
        (e) => e.kind is EntityKind$InlineContent,
      );

      expect(embed.offset, greaterThanOrEqualTo(spoiler.offset));
      expect(embed.end, lessThanOrEqualTo(spoiler.end));
    });

    test('has a mention, a username and a hashtag', () {
      expect(kinds(messages[8]), [
        const EntityKind.mention('42'),
        const EntityKind.username('bob'),
        const EntityKind.hashtag('release'),
      ]);
    });

    test('has emoji-only messages for each layout', () {
      // Between the text bodies and the documents at the end.
      final emoji = messages.sublist(
        10,
        messages.length - BundledDocuments.all.length,
      );
      expect(
        [for (final message in emoji) message.emojiOnly?.items.length],
        [
          // The unicode emoji, the animated one, the four Lottie stickers, the
          // four static ones and the ten video items.
          ...List.filled(20, 1),
          3, 5, 12, 3,
        ],
      );
      expect(emoji.last.emojiOnly!.items.map((item) => item.lineBreaksBefore), [
        0,
        2,
        0,
      ]);
    });

    test('ends with each demo document, sent as a document row', () {
      final documents = messages.skip(
        messages.length - BundledDocuments.all.length,
      );

      expect(
        [for (final message in documents) message.content],
        [
          for (final document in BundledDocuments.all)
            ChatBodyMarkdown.received(BundledDocuments.bodyOf(document.id)),
        ],
      );
      expect(documents.every((message) => message.emojiOnly == null), isTrue);
    });

    test('has each Lottie sticker of the pack as a lone document', () {
      // After the lone unicode emoji and the lone animated emoji.
      final stickers = messages
          .skip(12)
          .take(LottieStickerPack.stickers.length);

      expect(
        [
          for (final message in stickers)
            message.emojiOnly?.items.map((item) => item.key).single,
        ],
        [for (final sticker in LottieStickerPack.stickers) sticker.key],
      );
    });

    test('has each static sticker of the pack as a lone document', () {
      // After the lone emoji and the Lottie stickers.
      final stickers = messages
          .skip(12 + LottieStickerPack.stickers.length)
          .take(StaticStickerPack.stickers.length);

      expect(
        [
          for (final message in stickers)
            message.emojiOnly?.items.map((item) => item.key).single,
        ],
        [for (final sticker in StaticStickerPack.stickers) sticker.key],
      );
    });

    test('has each WebM sticker, MP4 clip and GIF of the video pack as a lone '
        'document', () {
      // After the lone emoji, the Lottie stickers and the static ones.
      final items = messages
          .skip(
            12 +
                LottieStickerPack.stickers.length +
                StaticStickerPack.stickers.length,
          )
          .take(VideoStickerPack.items.length);

      expect(
        [
          for (final message in items)
            message.emojiOnly?.items.map((item) => item.key).single,
        ],
        [for (final item in VideoStickerPack.items) item.key],
      );
    });

    test('has no emoji-only message among the text ones', () {
      expect(
        messages.take(10).map((message) => message.emojiOnly),
        everyElement(isNull),
      );
    });
  });
}
