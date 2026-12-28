/// The chat screen over the showcase conversation: what the host does with
/// the interactions the inline layer reports, and the large-emoji setting.
library;

import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/showcase_bodies.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeMenuRow;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_pages/panel_pages.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

/// Global point over rendered-text `[from, to)` of block 0 of [messageId].
Offset _pointOn(
  ChatSelectionController selection,
  int messageId,
  int from,
  int to,
) {
  final surface = selection.surfaceFor(messageId)!;
  final boxes = surface.localBoxesForRange(0, from, to);
  return (surface as RenderBox).localToGlobal(boxes.first.center);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late GeneratedChatDataSource source;
  late SoftKeyboardPort$Fake keyboard;

  setUp(() {
    keyboard = SoftKeyboardPort$Fake();
    source = GeneratedChatDataSource(
      messageCount: ShowcaseBodies.all.length,
      style: GeneratedMessageStyle.showcase,
    );
  });
  tearDown(() => keyboard.dispose());

  // The platform override is a foundation debug variable: it has to be unset
  // before the test body ends, so it cannot live in a tearDown.
  void screenTest(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          await body(tester);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });

  // A tall window, so that every message of the showcase is mounted.
  Future<ChatSelectionController> openChat(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(500, 12000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () async => source,
          ),
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    return tester
        .widget<ChatScrollView>(find.byType(ChatScrollView))
        .selectionController!;
  }

  // Long enough for a pack lookup and the sheet's entrance.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // The emoji-only body that shows the lone document [key].
  Finder stickerBody(WidgetTester tester, ContentKey key) {
    final body = find.byWidgetPredicate(
      (widget) =>
          widget is ChatEmojiBody &&
          widget.sticker != null &&
          widget.emojiOnly.items.single.key == key,
    );
    expect(body, findsOneWidget);
    return body;
  }

  Future<void> tapAndRead(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 100));
  }

  group('the host handles', () {
    screenTest('a mention, a username and a hashtag', (tester) async {
      final selection = await openChat(tester);

      // Message 8: "Thanks @Ann and bob, see #release for notes".
      await tapAndRead(tester, _pointOn(selection, 8, 7, 11));
      expect(find.text('User Profile: @Ann (id 42)'), findsOneWidget);

      await tapAndRead(tester, _pointOn(selection, 8, 16, 19));
      expect(find.text('Resolving username: bob'), findsOneWidget);

      await tapAndRead(tester, _pointOn(selection, 8, 26, 34));
      expect(find.text('Search: #release'), findsOneWidget);
    });

    screenTest('an inline custom emoji', (tester) async {
      final selection = await openChat(tester);

      // Message 0: the first custom emoji follows "Launch day ".
      await tapAndRead(tester, _pointOn(selection, 0, 11, 12));
      await settle(tester);

      final sheet = find.byType(EmojiPackSheet);
      expect(sheet, findsOneWidget);
      expect(tester.widget<EmojiPackSheet>(sheet).packIds, [
        AnimatedEmojiPack.packId,
      ]);
      expect(find.textContaining('Emoji pack of'), findsNothing);
    });

    screenTest('the sticker of an emoji-only message', (tester) async {
      await openChat(tester);

      // Message 10 is a lone thumbs-up.
      final sticker = find.byWidgetPredicate(
        (widget) =>
            widget is ChatEmojiBody &&
            widget.messageId == 10 &&
            widget.sticker != null,
      );
      expect(sticker, findsOneWidget);
      await tapAndRead(tester, tester.getCenter(sticker));

      // The tap is a direct interaction: the stub batches it and, after the
      // debounce, says that nothing is sent yet.
      expect(
        find.text(TestL10n.en.notBuilt(NotBuilt.emojiEffect.name)),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(
        find.text(TestL10n.en.notBuilt(NotBuilt.emojiEffect.name)),
        findsOneWidget,
      );
      expect(find.textContaining('Sticker pack'), findsNothing);
    });

    screenTest('the sticker of a custom emoji has no effect: its pack', (
      tester,
    ) async {
      await openChat(tester);

      // Message 11 is a lone custom emoji.
      final sticker = find.byWidgetPredicate(
        (widget) =>
            widget is ChatEmojiBody &&
            widget.messageId == 11 &&
            widget.emojiOnly.items.single.key is ContentKey$Document,
      );
      expect(sticker, findsOneWidget);
      await tapAndRead(tester, tester.getCenter(sticker));
      await settle(tester);

      expect(find.byType(EmojiPackSheet), findsOneWidget);
      expect(
        tester.widget<EmojiPackSheet>(find.byType(EmojiPackSheet)).packIds,
        [AnimatedEmojiPack.packId],
      );
      expect(find.textContaining('Sticker pack of'), findsNothing);
    });

    screenTest('a sticker of a pack opens its sticker sheet', (tester) async {
      await openChat(tester);

      final sticker = stickerBody(tester, LottieStickerPack.stickers.first.key);
      await tapAndRead(tester, tester.getCenter(sticker));
      await settle(tester);

      final sheet = find.byType(StickerPackSheet);
      expect(sheet, findsOneWidget);
      expect(
        tester.widget<StickerPackSheet>(sheet).pack,
        LottieStickerPack.packId,
      );
      // The chat allows stickers: the sheet can send through the composer.
      expect(tester.widget<StickerPackSheet>(sheet).onPick, isNotNull);
    });

    // The sheet plays its own stickers: the clock
    // is not paused under it, only the chat (ticket 128).
    screenTest('a sticker sheet leaves the clock playing', (tester) async {
      await openChat(tester);
      final clock = dependencies.assets.clock;

      final sticker = stickerBody(tester, LottieStickerPack.stickers.first.key);
      await tapAndRead(tester, tester.getCenter(sticker));
      await settle(tester);

      expect(find.byType(StickerPackSheet), findsOneWidget);
      expect(clock.pausedLayers, isEmpty);

      Navigator.of(tester.element(find.byType(StickerPackSheet))).pop();
      await settle(tester);
      expect(find.byType(StickerPackSheet), findsNothing);
      expect(clock.pausedLayers, isEmpty);
    });

    screenTest('a GIF opens nothing', (tester) async {
      await openChat(tester);

      final gif = VideoStickerPack.items.firstWhere(
        (item) => item.descriptor.pack == null,
      );
      await tapAndRead(tester, tester.getCenter(stickerBody(tester, gif.key)));
      await settle(tester);

      expect(find.byType(StickerPackSheet), findsNothing);
      expect(find.byType(EmojiPackSheet), findsNothing);
      expect(find.byType(BulletinCard), findsNothing);
    });

    screenTest('the menu of a message with custom emoji offers their pack', (
      tester,
    ) async {
      final selection = await openChat(tester);

      // Message 0: a tap on "Launch" opens the message's menu.
      await tapAndRead(tester, _pointOn(selection, 0, 0, 6));
      await settle(tester);
      final entry = find.text(
        'This message contains emoji from ${AnimatedEmojiPack.title} pack.',
        findRichText: true,
      );
      expect(entry, findsOneWidget);

      await tester.tap(entry);
      await settle(tester);

      final sheet = find.byType(EmojiPackSheet);
      expect(sheet, findsOneWidget);
      expect(tester.widget<EmojiPackSheet>(sheet).packIds, [
        AnimatedEmojiPack.packId,
      ]);
    });

    screenTest('a spoiler: a tap reveals it, with no host action', (
      tester,
    ) async {
      final selection = await openChat(tester);
      expect(selection.spoilers.isRevealed(6), isFalse);

      // Message 6: "The answer is forty-two and nothing else".
      await tapAndRead(tester, _pointOn(selection, 6, 14, 23));

      expect(selection.spoilers.isRevealed(6), isTrue);
      expect(find.byType(BulletinCard), findsNothing);
    });
  });

  group('the large-emoji setting', () {
    screenTest('turns the emoji-only bodies on and off, and is kept', (
      tester,
    ) async {
      await openChat(tester);
      // Six messages of emoji, and one sticker each of the Lottie pack and of
      // the static one, and one item each of the video pack.
      final emojiOnly =
          6 +
          LottieStickerPack.stickers.length +
          StaticStickerPack.stickers.length +
          VideoStickerPack.items.length;
      expect(emojiOnly, 24);
      expect(find.byType(ChatEmojiBody), findsNWidgets(emojiOnly));

      // From the chat's menu, in the settings.
      // The stickers play on: no settling, a fixed stretch of frames.
      Future<void> wait() async {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      Future<void> flip() async {
        await tester.tap(find.byKey(ChatHeader.menuKey));
        await wait();
        await tester.tap(find.byKey(ChromeMenuRow.keyOf('settings')));
        await wait();
        await tester.tap(find.byKey(SettingsPage.largeEmojiKey));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byKey(SettingsPage.backKey));
        await wait();
      }

      await flip();

      expect(find.byType(ChatEmojiBody), findsNothing);
      expect(dependencies.chatStores.messages.largeEmoji.value.value, isFalse);

      await flip();

      expect(find.byType(ChatEmojiBody), findsNWidgets(emojiOnly));
    });
  });
}
