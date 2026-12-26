/// A message of one video item (a WebM sticker, an MP4 clip, a GIF), as the
/// showcase chat sends it: it is built as a sticker (art without a bubble),
/// asks the asset cache for the pack's document, and loops.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/gif_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final sticker in [
    VideoStickerPack.stickers.first,
    VideoStickerPack.clips.first,
    VideoStickerPack.gifs.first,
  ])
    testWidgets('a lone ${sticker.extension} builds as a sticker and asks the '
        'cache for its document', (tester) async {
      final producer = FakeAssetProducer();
      final scope = ContentAssetScope.withMedia(producer: producer);
      final policy = ValueNotifier(const LargeEmojiPolicy(enabled: true));
      final selection = ChatSelectionController();
      final host = MessageBodyContext(
        documents: BundledDocuments.document,
        stickerFor: AnimatedEmojiPack.stickerFor,
        assets: scope,
        policy: policy,
      );
      addTearDown(() {
        selection.dispose();
        policy.dispose();
        scope.dispose();
      });
      final emojiOnly = EmojiOnly([EmojiOnlyItem(sticker.key)]);
      expect(host.stickerOf(emojiOnly), sticker.key);
      expect(host.playbackFor(sticker.key).loops, isTrue);

      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) =>
              MessageTokensScope(tokens: MessageTokens.dark, child: child!),

          home: Scaffold(
            body: EmojiMessage(
              messageId: 1,
              emojiOnly: emojiOnly,
              selection: selection,
              host: host,
              createdAt: DateTime(2026, 1, 1, 9, 5),
              isOutgoing: false,
              policy: const ChatEmojiPolicy.android(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(ChatEmojiBody), findsOneWidget);
      expect(
        producer.attempts.map((attempt) => attempt.request.key.contentKey),
        contains(sticker.key),
      );
    });

  group('the GIF badge', () {
    final gif = VideoStickerPack.gifs.first;

    Future<void> pumpGif(
      WidgetTester tester, {
      required ChatEmojiPolicy policy,
      bool hovered = false,
    }) async {
      final scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
      final large = ValueNotifier(const LargeEmojiPolicy(enabled: true));
      final selection = ChatSelectionController();
      final host = MessageBodyContext(
        documents: BundledDocuments.document,
        stickerFor: AnimatedEmojiPack.stickerFor,
        assets: scope,
        policy: large,
        describe: BundledPacks.describe,
      );
      addTearDown(() {
        selection.dispose();
        large.dispose();
        scope.dispose();
      });
      tester.view
        ..physicalSize = const Size(800, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) =>
              MessageTokensScope(tokens: MessageTokens.dark, child: child!),

          home: Scaffold(
            body: EmojiMessage(
              messageId: 1,
              emojiOnly: EmojiOnly([EmojiOnlyItem(gif.key)]),
              selection: selection,
              host: host,
              createdAt: DateTime(2026, 1, 1, 9, 5),
              isOutgoing: false,
              hovered: hovered,
              policy: policy,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('on desktop shows over a hovered GIF, at its top left corner', (
      tester,
    ) async {
      await pumpGif(
        tester,
        policy: const ChatEmojiPolicy.desktop(),
        hovered: true,
      );

      expect(find.text('GIF'), findsOneWidget);
      final art = tester.getRect(find.byType(ChatEmojiBody));
      final badge = tester.getRect(find.byType(GifBadge));
      expect(badge.topLeft, art.topLeft + const Offset(4, 4));
    });

    testWidgets('is not shown when the pointer is elsewhere, or on mobile', (
      tester,
    ) async {
      await pumpGif(tester, policy: const ChatEmojiPolicy.desktop());
      expect(find.text('GIF'), findsNothing);

      await pumpGif(
        tester,
        policy: const ChatEmojiPolicy.android(),
        hovered: true,
      );
      expect(find.text('GIF'), findsNothing);
    });
  });
}
