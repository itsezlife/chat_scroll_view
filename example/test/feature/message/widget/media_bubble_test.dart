/// The demo's media messages in a chat list: their items and cards render
/// through the message media bubble, and a tap on each reaches the host.
///
/// **Seam:** `MessageBubble` rows of a mounted `ChatScrollView` whose
/// body host carries a `MessageMediaBinding` with recording callbacks, over a
/// `ContentAssetScope` with a `FakeAssetProducer`; a received preview
/// without a page is looked up through a `FakeLinkPreviewResolver`.
library;

import 'dart:math' as math;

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
import 'package:chat_scroll_view_example/src/feature/message/widget/media_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/message_media_taps_fake.dart';
import '../../../support/test_account.dart';
import '../../../support/test_l10n.dart';

final class _Source extends ChatDataSource {
  _Source(List<IChatMessage> messages) {
    messages.forEach(upsertMessage);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: messages.length - 1,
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

final _page = LinkPreview(
  url: Uri.parse('https://site.example/a'),
  siteName: 'Site',
  title: 'A page',
  description: const RichText.plain('About the page.'),
);

void main() {
  late ContentAssetScope scope;
  late ValueNotifier<LargeEmojiPolicy> emoji;
  late MessageMediaState state;
  late FakeLinkPreviewResolver resolver;
  late MessageMediaTaps$Fake taps;

  setUp(() {
    scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    state = MessageMediaState();
    resolver = FakeLinkPreviewResolver();
    taps = MessageMediaTaps$Fake();
    addTearDown(scope.dispose);
    addTearDown(emoji.dispose);
    addTearDown(state.dispose);
  });

  Future<MessageMediaBinding> pump(
    WidgetTester tester,
    List<SeedMediaMessage> messages, {
    String sender = 'Alice',
    MessageRunLayout? run,
    MessageMediaPolicy policy = const MessageMediaPolicy.android(),
    double width = 420,
  }) async {
    final media = MessageMediaBinding(
      chatId: const ChatId('chat-1'),
      resolver: resolver,
      policy: policy,
      taps: taps,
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
    final controller = ChatScrollController()..jumpTo(messages.length - 1);
    final source = _Source([
      for (final (id, message) in messages.indexed)
        message.toMessage(
          id: id,
          sender: SeedPerson(const UserId(SeedPerson.firstId), sender),
          time: DateTime.utc(2026),
        ),
    ]);
    addTearDown(selection.dispose);
    addTearDown(controller.dispose);
    addTearDown(source.dispose);
    tester.view
      ..physicalSize = Size(width, 4000)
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
                        isOutgoing:
                            message.sender == 'gnprice' ||
                            message.sender == 'Hixie',
                        message: message,
                        runLayout: run ?? runLayout,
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
    return media;
  }

  Finder cellOf(String id) => find.byKey(ValueKey(MediaItemId(id)));

  testWidgets('an album renders a cell per item, and a tap on one opens the '
      'viewer on the album at its index', (tester) async {
    await pump(tester, [
      SeedMediaMessage(
        body: 'Three',
        parts: [
          for (final photo in [
            BundledPhotos.harbour,
            BundledPhotos.cliff,
            BundledPhotos.meadow,
          ])
            (descriptor: photo.descriptor, kind: null, spoiler: false),
        ],
      ),
    ]);

    expect(find.byType(MediaBubble), findsOneWidget);
    expect(find.byType(MessageMediaBubbleLayout), findsOneWidget);
    for (final id in ['0.0', '0.1', '0.2']) {
      expect(cellOf(id), findsOneWidget, reason: id);
    }

    await tester.tapAt(
      tester.getRect(cellOf('0.1')).topLeft + const Offset(8, 8),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(taps.opened, hasLength(1));
    final request = taps.opened.single;
    expect(request.messageId, 0);
    expect(request.items, [
      const MediaItemId('0.0'),
      const MediaItemId('0.1'),
      const MediaItemId('0.2'),
    ]);
    expect(request.index, 1);
    expect(request.originRect, tester.getRect(cellOf('0.1')));
  });

  testWidgets('the time over the media fades with the cell the viewer '
      'hides, and comes back when it lets go', (tester) async {
    await pump(tester, [
      SeedMediaMessage(
        parts: [
          (
            descriptor: BundledPhotos.harbour.descriptor,
            kind: null,
            spoiler: false,
          ),
        ],
      ),
    ]);
    double pillOpacity() => tester
        .widget<FadeTransition>(
          find
              .ancestor(
                of: find.byType(MessageMeta),
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity
        .value;
    expect(pillOpacity(), 1);

    state.setViewerHidden(const MediaItemId('0.0'), hidden: true);
    await tester.pump();
    expect(pillOpacity(), 0);

    state.setViewerHidden(const MediaItemId('0.0'), hidden: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(pillOpacity(), 1);
  });

  testWidgets('a card the sender attached renders, and a tap on it reaches '
      'the host with its part', (tester) async {
    await pump(tester, [
      SeedMediaMessage(
        body: 'Read https://site.example/a',
        linkPreview: MessageLinkPreview(
          options: LinkPreviewOptions(url: _page.url),
          page: _page,
        ),
      ),
    ]);

    expect(find.text('A page'), findsOneWidget);
    await tester.tap(find.text('A page'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(taps.cards, hasLength(1));
    expect(taps.cards.single.$1, 0);
    expect(taps.cards.single.$2.zone, LinkPreviewZone.body);
    expect(resolver.calls, isEmpty);
  });

  testWidgets('a preview without a page is looked up once and drawn when it '
      'loads', (tester) async {
    resolver.answer([_page.url], _page);
    await pump(tester, [
      SeedMediaMessage(
        body: 'Looked up: https://site.example/a',
        linkPreview: MessageLinkPreview(
          options: LinkPreviewOptions(url: _page.url),
        ),
      ),
    ]);
    expect(find.text('A page'), findsNothing);
    expect(resolver.calls, [
      [_page.url],
    ]);

    resolver.completeAll();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('A page'), findsOneWidget);
    // A rebuild asks again for nothing.
    await tester.pump(const Duration(seconds: 1));
    expect(resolver.calls, hasLength(1));
  });

  testWidgets('a hidden spoiler takes the first tap, which the chat state '
      'remembers', (tester) async {
    await pump(tester, [
      SeedMediaMessage(
        parts: [
          (
            descriptor: BundledPhotos.lagoon.descriptor,
            kind: null,
            spoiler: true,
          ),
        ],
      ),
    ]);

    await tester.tap(cellOf('0.0'));
    await tester.pump(const Duration(seconds: 1));

    expect(state.isSpoilerRevealed(const MediaItemId('0.0')), isTrue);
    expect(taps.opened, isEmpty);
  });

  test('every demo media message carries ids from its message, file names '
      'and media types', () {
    for (final (id, template) in SeedMediaMessages.all.indexed) {
      final message = template.toMessage(
        id: id,
        sender: TestAccount.alice,
        time: DateTime.utc(2026),
      );
      expect(message.hasMedia, isTrue, reason: '$id');
      for (final (index, item) in message.media.indexed) {
        expect(item.id, MediaItemId('$id.$index'));
        // What is recorded in a chat has no name.
        if (item.kind != MediaItemKind.voice &&
            item.kind != MediaItemKind.round) {
          expect(item.descriptor.fileName, isNotNull, reason: '$id.$index');
        }
        expect(item.descriptor.mimeType, isNotNull, reason: '$id.$index');
      }
    }
  });

  testWidgets('an outgoing album inside its group: the tiles at the '
      'bubble\'s right corners are no rounder than the bubble there, the '
      'left ones keep the bubble\'s large corners', (tester) async {
    await pump(
      tester,
      [
        SeedMediaMessage(
          parts: [
            (
              descriptor: BundledPhotos.cliff.descriptor,
              kind: null,
              spoiler: false,
            ),
            (
              descriptor: BundledPhotos.meadow.descriptor,
              kind: null,
              spoiler: false,
            ),
          ],
        ),
      ],
      sender: 'gnprice',
      run: const MessageRunLayout(
        isFirstInSenderRun: false,
        isLastInSenderRun: false,
      ),
    );
    final bubble = tester.widget<MediaBubble>(find.byType(MediaBubble));
    expect(bubble.isOutgoing, isTrue);
    final outline = bubble.borderRadius;
    // The bubble's group pins its right corners (the sender's side).
    expect(outline.topRight.x, lessThan(outline.topLeft.x));
    final layout = tester
        .widget<MessageMediaView>(find.byType(MessageMediaView))
        .layout;
    final cells = [for (final block in layout.blocks) ...block.cells];
    // The right column's outer corners, and the left's, at the bubble's
    // edge: the bubble's own corner there less Android's inset of 2.
    double most(double Function(MediaCornerRadii radii) corner) =>
        cells.map((cell) => corner(cell.radii)).reduce(math.max);
    expect(most((r) => r.topRight), outline.topRight.x - 2);
    expect(most((r) => r.bottomRight), outline.bottomRight.x - 2);
    expect(most((r) => r.topLeft), outline.topLeft.x - 2);
    expect(most((r) => r.bottomLeft), outline.bottomLeft.x - 2);
  });

  testWidgets('a file row\'s box takes the bubble\'s side: on an outgoing '
      'bubble its disc is the bubble\'s text colour and its icon the '
      'bubble\'s colour; on an incoming one the accent and white', (
    tester,
  ) async {
    MediaFileDisc discOf(String id) => tester.widget<MediaFileDisc>(
      find.descendant(of: cellOf(id), matching: find.byType(MediaFileDisc)),
    );
    const file = (
      descriptor: ContentDescriptor(
        key: ContentKey.document('notes'),
        fileName: 'notes.txt',
        byteSize: 120,
      ),
      kind: MediaItemKind.file,
      spoiler: false,
    );
    await pump(tester, [
      const SeedMediaMessage(parts: [file]),
    ], sender: 'gnprice');
    final bubble = tester.widget<MediaBubble>(find.byType(MediaBubble));
    expect(bubble.isOutgoing, isTrue);
    expect(discOf('0.0').color, bubble.textStyle.color);
    expect(discOf('0.0').iconColor, bubble.color);

    await pump(tester, [
      const SeedMediaMessage(parts: [file]),
    ]);
    expect(discOf('0.0').color, const ChromePalette.dark().accent);
    expect(discOf('0.0').iconColor, const Color(0xFFFFFFFF));
  });

  for (final (name, platform, policy) in [
    ('Android', TargetPlatform.android, const MessageMediaPolicy.android()),
    ('iOS', TargetPlatform.iOS, const MessageMediaPolicy.ios()),
    ('desktop', TargetPlatform.macOS, const MessageMediaPolicy.desktop()),
  ]) {
    for (final outgoing in [true, false]) {
      testWidgets('$name: every tile of a six-photo album '
          '(${outgoing ? 'outgoing' : 'incoming'}) stays inside the bubble, '
          'its inset in from each side', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        await pump(
          tester,
          [
            SeedMediaMessage(
              parts: [
                for (final photo in [
                  BundledPhotos.harbour,
                  BundledPhotos.cliff,
                  BundledPhotos.meadow,
                  BundledPhotos.skyline,
                  BundledPhotos.tower,
                  BundledPhotos.dunes,
                ])
                  (descriptor: photo.descriptor, kind: null, spoiler: false),
              ],
            ),
          ],
          sender: outgoing ? 'Hixie' : 'Alice',
          policy: policy,
          width: 440,
        );
        final bubble = tester.getRect(
          find
              .descendant(
                of: find.byType(MediaBubble),
                matching: find.byType(MediaBubbleBox),
              )
              .first,
        );
        final inset = policy.corners.bubbleInset;
        var right = double.negativeInfinity;
        var left = double.infinity;
        for (var i = 0; i < 6; i++) {
          final cell = tester.getRect(cellOf('0.$i'));
          right = math.max(right, cell.right);
          left = math.min(left, cell.left);
        }
        debugDefaultTargetPlatformOverride = null;
        expect(left, moreOrLessEquals(bubble.left + inset, epsilon: 0.01));
        expect(right, moreOrLessEquals(bubble.right - inset, epsilon: 0.01));
      });
    }
  }
}
