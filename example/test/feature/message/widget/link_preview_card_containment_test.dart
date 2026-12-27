/// A link preview card stays inside its bubble: whatever the page's text
/// length, with or without media, on every platform's policy, the card is
/// laid out within the bubble's width and keeps its trailing inset.
///
/// **Seam:** `MessageBubble` rows of a mounted `ChatScrollView`, each a
/// text message with a card the sender attached; the card's rect against
/// the bubble's painted rect.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/test_l10n.dart';

final class _Source extends ChatDataSource {
  _Source(IChatMessage message) {
    upsertMessage(message);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: 0,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

enum _Media { none, small, large }

const _short = (site: 'Site', title: 'A page', description: 'About it.');
const _medium = (
  site: 'Grand Theft GTA',
  title: 'Grand Theft GTA | Play',
  description: 'Welcome to Vice City.',
);
const _long = (
  site: 'Grand Theft GTA',
  title: 'Grand Theft GTA | Play in Your Browser',
  description:
      'Welcome to Vice City. Grab a controller or set up your keyboard, turn '
      'up the sound, and launch Grand Theft GTA right in your browser.',
);
const _unbroken = (
  site: 'grandtheftgta.com',
  title: 'GrandTheftGTAPlayInYourBrowserWithoutAnySpaceToWrapAt',
  description:
      'WelcomeToViceCityGrabAControllerOrSetUpYourKeyboardTurnUpTheSound',
);

void main() {
  late ContentAssetScope scope;
  late ValueNotifier<LargeEmojiPolicy> emoji;
  late MessageMediaState state;

  setUp(() {
    scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    state = MessageMediaState();
    addTearDown(scope.dispose);
    addTearDown(emoji.dispose);
    addTearDown(state.dispose);
  });

  Future<void> pump(
    WidgetTester tester, {
    required MessageMediaPolicy policy,
    required String sender,
    required LinkPreview page,
    required double width,
  }) async {
    final media = MessageMediaBinding(
      chatId: const ChatId('chat-1'),
      resolver: FakeLinkPreviewResolver(),
      policy: policy,
    );
    addTearDown(media.dispose);
    final host = MessageBodyContext(
      documents: BundledDocuments.document,
      stickerFor: AnimatedEmojiPack.stickerFor,
      assets: scope,
      policy: emoji,
      media: media,
    );
    final selection = ChatSelectionController(chatId: 'chat-1');
    final controller = ChatScrollController()..jumpTo(0);
    final source = _Source(
      SeedMediaMessage(
        body: page.url.toString(),
        linkPreview: MessageLinkPreview(
          options: LinkPreviewOptions(url: page.url),
          page: page,
        ),
      ).toMessage(
        id: 0,
        sender: SeedPerson(const UserId(SeedPerson.firstId), sender),
        time: DateTime.utc(2026),
      ),
    );
    addTearDown(selection.dispose);
    addTearDown(controller.dispose);
    addTearDown(source.dispose);
    tester.view
      ..physicalSize = Size(width, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(strings: TestL10n.chrome, child: child!),
        ),
        home: ContentAssetProvider(
          scope: scope,
          child: MessageMediaStateScope(
            state: state,
            child: Scaffold(
              body: ChatScrollView(
                dataSource: source,
                controller: controller,
                selectionController: selection,
                messageBuilder: (context, id, message, status, runLayout) =>
                    switch (message) {
                      final message? => MessageBubble(
                        isOutgoing: message.sender == 'Hixie',
                        message: message,
                        selection: selection,
                        host: host,
                      ),
                      null => const SizedBox(height: 40),
                    },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  // The bubble: the shadowed box the card's body is drawn in.
  Rect bubbleOf(WidgetTester tester, Finder card) => tester.getRect(
    find
        .ancestor(
          of: card,
          matching: find.byWidgetPredicate(
            (widget) => switch (widget) {
              MediaBubbleBox(decoration: BoxDecoration(:final boxShadow?)) =>
                boxShadow.isNotEmpty,
              _ => false,
            },
          ),
        )
        .first,
  );

  final policies = <String, MessageMediaPolicy>{
    'android': const MessageMediaPolicy.android(),
    'ios': const MessageMediaPolicy.ios(),
    'desktop': const MessageMediaPolicy.desktop(),
  };
  for (final MapEntry(key: platform, value: policy) in policies.entries) {
    for (final sender in ['Hixie', 'Alice']) {
      final direction = sender == 'Hixie' ? 'outgoing' : 'incoming';
      testWidgets('$platform, $direction: the card stays inside the bubble '
          'for every text length, with and without media', (tester) async {
        final outerRight = policy.linkPreview.metrics.outerRight;
        for (final width in [360.0, 412.0]) {
          for (final text in [_short, _medium, _long, _unbroken]) {
            for (final media in _Media.values) {
              final page = LinkPreview(
                url: Uri.parse('https://grandtheftgta.com/'),
                siteName: text.site,
                title: text.title,
                description: RichText.plain(text.description),
                photo: media == _Media.none
                    ? null
                    : BundledPhotos.harbour.descriptor,
                hasLargeMedia: switch (media) {
                  _Media.none => null,
                  _Media.small => false,
                  _Media.large => true,
                },
              );
              await pump(
                tester,
                policy: policy,
                sender: sender,
                page: page,
                width: width,
              );
              final card = find.byKey(const ValueKey('linkPreviewCard'));
              expect(card, findsOneWidget);
              final bubble = bubbleOf(tester, card);
              final rect = tester.getRect(card);
              final what = '$width wide, "${text.title}", media ${media.name}';
              expect(
                rect.left,
                greaterThanOrEqualTo(bubble.left),
                reason: 'card left in the bubble: $what',
              );
              expect(
                rect.right,
                lessThanOrEqualTo(bubble.right - outerRight + 0.01),
                reason:
                    'card $rect keeps its $outerRight trailing inset in '
                    'bubble $bubble: $what',
              );
              await tester.pumpWidget(const SizedBox());
            }
          }
        }
      });
    }
  }
}
