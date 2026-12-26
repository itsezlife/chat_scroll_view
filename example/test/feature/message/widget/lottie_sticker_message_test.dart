/// A message of one Lottie sticker, as the showcase chat sends it: it is built
/// as a sticker (art without a bubble), asks the asset cache for the pack's
/// document, and loops.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a lone Lottie sticker builds as a sticker and asks the cache '
      'for its document', (tester) async {
    final sticker = LottieStickerPack.stickers.first;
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
}
