/// The user's outgoing media message in the chat: its row carries the
/// items, so the bubble draws them with the message's send state and its
/// time pill follows the status; a failed one's error badge sits by the
/// time over the media and answers inside the media's own hit order; an
/// item dropped by its cross leaves the bubble.
///
/// **Seam:** `MessageBubble` rows of a mounted `ChatScrollView` over a
/// chat bound to a `AppOutbox` (fake transfers, the fake server), with a
/// body host carrying a `MessageMediaBinding`; observed through the widget tree
/// and the selection facade's hit resolution.
library;

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/content/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/delivery_mark_motion.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/failed_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/media_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeLinkPreviewResolver;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/message_media_taps_fake.dart';
import '../../../support/test_l10n.dart';
import '../../../support/test_outbox.dart';

void main() {
  const chat = ChatId('c1');
  const history = 3;

  late ContentAssetScope scope;
  late ValueNotifier<LargeEmojiPolicy> emoji;
  late MessageMediaState state;
  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late AppOutbox demo;
  late GeneratedChatDataSource source;
  late OutboxChat bound;
  late ChatSelectionController selection;
  late FakeTrackedTransfers tracked;
  late FakeAssetProducer producer;
  late MessageMediaTaps$Fake taps;
  late WidgetTester tester_;

  setUp(() {
    tracked = FakeTrackedTransfers();
    producer = FakeAssetProducer();
    taps = MessageMediaTaps$Fake();
    scope = ContentAssetScope.withMedia(producer: producer, tracked: tracked);
    emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    state = MessageMediaState();
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(peerDelay: Duration.zero);
    demo = TestOutbox.over(
      transfers,
      server: server,
      latency: AccountMessages$Fake.defaultLatency,
    );
    source = GeneratedChatDataSource(messageCount: history);
    addTearDown(scope.dispose);
    addTearDown(emoji.dispose);
    addTearDown(state.dispose);
    addTearDown(demo.dispose);
  });

  PreparedMedia prepared(String path) => PreparedMedia(
    kind: PreparedKind.photo,
    path: path,
    isOriginal: false,
    byteSize: 100,
    dimensions: const MediaDimensions(400, 300),
  );

  Future<void> pump(
    WidgetTester tester, {
    MessageMediaPolicy policy = const MessageMediaPolicy.android(),
  }) async {
    bound = demo.chat(chat);
    await tester.runAsync(() => bound.bind(source).restore());
    final media = MessageMediaBinding(
      chatId: chat,
      resolver: FakeLinkPreviewResolver(),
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
    selection = ChatSelectionController(chatId: chat);
    final controller = ChatScrollController();
    addTearDown(selection.dispose);
    addTearDown(controller.dispose);
    tester.view
      ..physicalSize = const Size(420, 2000)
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
                        isOutgoing: message.isFrom(AccountSession$Fake.me.id),
                        message: message,
                        selection: selection,
                        host: host,
                        delivery: MessageDelivery$Outbox(bound.binding),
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
  }

  ({int id, List<MediaItemId> items, List<MediaKey> keys}) sendAlbum() {
    final message = bound
        .sendPlanned(
          [
            PlannedSend.group([
              AttachItems.photo('p1', width: 400, height: 300),
              AttachItems.photo('p2', width: 400, height: 300),
            ], form: SendForm.media),
          ],
          bodies: [''],
          prepared: {
            const AttachItemId('p1'): prepared('/p1.jpg'),
            const AttachItemId('p2'): prepared('/p2.jpg'),
          },
        )
        .single!;
    return (
      id: message.position,
      items: [for (final item in message.items) item.id],
      keys: [for (final item in message.items) item.localKey.mediaKey],
    );
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Finder cellOf(MediaItemId id) => find.byKey(ValueKey(id));

  testWidgets('the bubble draws the items, sending, with the time pill '
      'following the status', (tester) async {
    await pump(tester);
    final sent = sendAlbum();
    await settle(tester);

    expect(cellOf(sent.items.first), findsOneWidget);
    expect(cellOf(sent.items.last), findsOneWidget);
    expect(
      tester
          .widget<MessageMediaBubbleLayout>(
            find.byType(MessageMediaBubbleLayout),
          )
          .sendState,
      MediaSendState.sending,
    );
    expect(
      tester
          .widget<DeliveryMeta>(
            find.descendant(
              of: find.byType(MessageMediaBubbleLayout),
              matching: find.byType(DeliveryMeta),
            ),
          )
          .delivery,
      DeliveryGlyph.sending,
    );
  });

  testWidgets("a failed one's badge sits over the media and answers in its "
      'hit order, ahead of the cell under it', (tester) async {
    await pump(tester);
    server.script(chat, ChatServerScript.reject);
    final sent = sendAlbum();
    await settle(tester);
    transfers.setState(
      transfers.jobs.single.id,
      const PublishJobState.publishing(),
    );
    await settle(tester);

    expect(bound.binding.isFailedAt(sent.id), isTrue);
    expect(
      tester
          .widget<MessageMediaBubbleLayout>(
            find.byType(MessageMediaBubbleLayout),
          )
          .sendState,
      MediaSendState.failed,
    );
    final badge = find.byType(FailedBadge);
    expect(badge, findsOneWidget);
    final media = tester.getRect(find.byType(MessageMediaView));
    expect(media.contains(tester.getCenter(badge)), isTrue);

    final onBadge = selection.resolveInlineHit(
      sent.id,
      tester.getCenter(badge),
    );
    expect(
      onBadge,
      isA<ChatInlineHit$BodyPart>()
          .having((h) => h.partId, 'part', isA<FailedBadgePart>())
          .having((h) => h.role, 'role', ChatBodyPartRole.menu),
    );
    final onCell = selection.resolveInlineHit(
      sent.id,
      tester.getRect(cellOf(sent.items.first)).topLeft + const Offset(8, 8),
    );
    expect(
      onCell,
      isA<ChatInlineHit$BodyPart>().having(
        (h) => h.partId,
        'part',
        isA<MediaHitPart>(),
      ),
    );
  });

  testWidgets(
    "on iOS a failed one's badge sits beside the media, level with its "
    'bottom, and still answers in its hit order',
    (tester) async {
      await pump(tester);
      server.script(chat, ChatServerScript.reject);
      final sent = sendAlbum();
      await settle(tester);
      transfers.setState(
        transfers.jobs.single.id,
        const PublishJobState.publishing(),
      );
      await settle(tester);

      expect(bound.binding.isFailedAt(sent.id), isTrue);
      final badge = find.byType(FailedBadge);
      expect(badge, findsOneWidget);
      // The bubble's row: the bubble and the badge beside it.
      final row = find.byType(MediaBubble);
      final bubble = tester.getRect(
        find.descendant(
          of: row,
          matching: find.byType(ChatMessageSurfaceBounds),
        ),
      );
      final drawn = tester.getRect(badge);
      expect(drawn.left, bubble.right + 2);
      expect(drawn.bottom, bubble.bottom);
      expect(drawn.right, tester.getRect(row).right);
      expect(
        selection.resolveInlineHit(sent.id, drawn.center),
        isA<ChatInlineHit$BodyPart>()
            .having((h) => h.partId, 'part', isA<FailedBadgePart>())
            .having((h) => h.role, 'role', ChatBodyPartRole.menu),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('a sending album of ten lays each item out in a cell of its '
      'own, its badge and status control inside it', (tester) async {
    await pump(tester);
    final message = bound
        .sendPlanned(
          [
            PlannedSend.group([
              for (var i = 0; i < 10; i++)
                i.isEven
                    ? AttachItems.video('v$i')
                    : AttachItems.photo('p$i', width: 1080, height: 2340),
            ], form: SendForm.media),
          ],
          bodies: [''],
        )
        .single!;
    await settle(tester);

    final cells = [
      for (final item in message.items) tester.getRect(cellOf(item.id)),
    ];
    for (final (index, cell) in cells.indexed) {
      for (final other in cells.skip(index + 1)) {
        expect(cell.intersect(other).isEmpty, isTrue, reason: '$cell $other');
      }
    }
    final checked = <Type, int>{};
    for (final (index, item) in message.items.indexed) {
      for (final part in [MediaBadge, MediaStatusControl]) {
        for (final element
            in find
                .descendant(of: cellOf(item.id), matching: find.byType(part))
                .evaluate()) {
          final drawn = tester.getRect(
            find.byElementPredicate((e) => identical(e, element)),
          );
          expect(
            cells[index].expandToInclude(drawn),
            cells[index],
            reason: '$part of item $index',
          );
          checked.update(part, (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }
    // Every video has its badge, every item its control.
    expect(checked, {MediaBadge: 5, MediaStatusControl: 10});
  });

  Future<({int id, List<MediaItemId> items, List<MediaKey> keys})> uploading(
    WidgetTester tester, {
    MessageMediaPolicy policy = const MessageMediaPolicy.android(),
  }) async {
    await pump(tester, policy: policy);
    final sent = sendAlbum();
    for (final key in sent.keys) {
      tracked.drive(key, const AssetTransfer.sending(10, 100));
    }
    await settle(tester);
    return sent;
  }

  for (final (name, policy, kind, cancels) in [
    (
      'android',
      const MessageMediaPolicy.android(),
      PointerDeviceKind.touch,
      false,
    ),
    ('ios', const MessageMediaPolicy.ios(), PointerDeviceKind.touch, false),
    (
      'desktop',
      const MessageMediaPolicy.desktop(),
      PointerDeviceKind.mouse,
      true,
    ),
    (
      'web with a mouse',
      MessageMediaPolicy.web(platform: TargetPlatform.macOS),
      PointerDeviceKind.mouse,
      true,
    ),
    (
      'web with a finger',
      MessageMediaPolicy.web(platform: TargetPlatform.macOS),
      PointerDeviceKind.touch,
      false,
    ),
  ]) {
    testWidgets('$name: a tap on the picture of an item that uploads '
        '${cancels ? 'cancels it' : 'does nothing'}, and opens no viewer', (
      tester,
    ) async {
      final sent = await uploading(tester, policy: policy);

      final first = tester.getRect(cellOf(sent.items.first));
      await tester.tapAt(first.topLeft + const Offset(12, 40), kind: kind);
      await tester.pump(const Duration(milliseconds: 500));

      expect(taps.opened, isEmpty);
      expect(tracked.cancels, cancels ? [sent.keys.first] : isEmpty);
    });
  }

  // An album of a video (12 s) and a photo, sent; the viewer left the video
  // at half way.
  Future<({MediaItemId video, MediaItemId photo})> watchedAlbum(
    WidgetTester tester,
    TargetPlatform platform,
  ) async {
    await pump(tester, policy: MessageMediaPolicy.forPlatform(platform));
    final message = bound
        .sendPlanned(
          [
            PlannedSend.group([
              AttachItems.video('v1'),
              AttachItems.photo('p1', width: 400, height: 300),
            ], form: SendForm.media),
          ],
          bodies: [''],
        )
        .single!;
    await settle(tester);
    final (video, photo) = (message.items.first.id, message.items.last.id);
    for (final id in [video, photo]) {
      state.setWatched(
        id,
        const MediaWatchPosition(
          position: Duration(seconds: 6),
          duration: Duration(seconds: 12),
        ),
      );
    }
    await tester.pump();
    return (video: video, photo: photo);
  }

  Finder barOf(MediaItemId item) =>
      find.descendant(of: cellOf(item), matching: find.byType(MediaWatchBar));

  for (final (platform, track, fill, height) in [
    (
      TargetPlatform.android,
      const Color(0xFFFFFFFF).withValues(alpha: 0.35),
      null,
      3.0,
    ),
    (
      TargetPlatform.iOS,
      const Color(0xFFFFFFFF).withValues(alpha: 0.5),
      const Color(0xFF0A84FF),
      3.0,
    ),
  ]) {
    testWidgets('${platform.name}: a video watched half way draws how far '
        'along its bottom edge; a photo draws none', (tester) async {
      tester_ = tester;
      final items = await watchedAlbum(tester, platform);

      expect(barOf(items.photo), findsNothing);
      final bar = barOf(items.video);
      expect(bar, findsOneWidget);
      final cell = tester.getRect(cellOf(items.video));
      expect(tester.getRect(bar).bottom, cell.bottom);
      expect(tester.getRect(bar).width, cell.width);
      final painter = find.descendant(
        of: bar,
        matching: find.byType(CustomPaint),
      );
      final width = cell.width;
      expect(
        tester.renderObject(painter.first),
        paints
          ..rect(
            rect: Rect.fromLTWH(0, cell.height - height, width, height),
            color: track,
          )
          ..something(
            (method, arguments) => switch (arguments) {
              // The watched part: to half way, in the platform's colour
              // (a paint keeps its colour in floats: compare the ARGB).
              [final Rect rect, final Paint paint] ||
              [RRect(outerRect: final rect), final Paint paint] =>
                (rect.right - width / 2).abs() < 0.01 &&
                    (fill == null || paint.color.toARGB32() == fill.toARGB32()),
              _ => false,
            },
          ),
      );
    }, variant: TargetPlatformVariant.only(platform));
  }

  // The viewer left a two-minute video a minute in: long enough for every
  // platform's rule.
  const minuteIn = MediaWatchPosition(
    position: Duration(minutes: 1),
    duration: Duration(minutes: 2),
  );

  testWidgets(
    'macOS: a lone watched video draws how far along its bottom edge',
    (tester) async {
      tester_ = tester;
      await pump(
        tester,
        policy: MessageMediaPolicy.forPlatform(TargetPlatform.macOS),
      );
      final message = bound
          .sendPlanned(
            [PlannedSend.single(AttachItems.video('v1'), form: SendForm.media)],
            bodies: [''],
          )
          .single!;
      await settle(tester);
      final video = message.items.single.id;
      state.setWatched(video, minuteIn);
      await tester.pump();

      final bar = barOf(video);
      expect(bar, findsOneWidget);
      final cell = tester.getRect(cellOf(video));
      expect(tester.getRect(bar).bottom, cell.bottom);
      expect(tester.getRect(bar).width, cell.width);
      expect(
        tester.renderObject(
          find.descendant(of: bar, matching: find.byType(CustomPaint)).first,
        ),
        paints..rect(
          rect: Rect.fromLTWH(0, cell.height - 4, cell.width, 4),
          color: const Color(0xC7FFFFFF),
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'macOS: a watched video in an album draws no watch progress',
    (tester) async {
      final items = await watchedAlbum(tester, TargetPlatform.macOS);
      state.setWatched(items.video, minuteIn);
      await tester.pump();
      expect(barOf(items.video), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  // The painter of the status control in [item]'s cell.
  RenderObject controlPaintOf(MediaItemId item) => tester_.renderObject(
    find
        .descendant(
          of: find.descendant(
            of: cellOf(item),
            matching: find.byType(MediaStatusControl),
          ),
          matching: find.byType(CustomPaint),
        )
        .first,
  );

  for (final (platform, at, alpha) in [
    // Held to a quarter of the 360 ms change, gone by its half.
    (TargetPlatform.android, 135, 0.5),
    (TargetPlatform.android, 60, 1.0),
    // Faded linearly over the 350 ms change.
    (TargetPlatform.macOS, 175, 0.5),
  ]) {
    testWidgets("${platform.name}: an album item's ring fades out as its "
        'cross turns into the check: at ${at}ms it is at $alpha', (
      tester,
    ) async {
      tester_ = tester;
      final sent = await uploading(
        tester,
        policy: MessageMediaPolicy.forPlatform(platform),
      );
      tracked.drive(sent.keys.first, const AssetTransfer.sending(100, 100));
      await settle(tester);

      tracked.drive(sent.keys.first, AssetTransfer.sent);
      await tester.pump();
      await tester.pump(Duration(milliseconds: at));

      expect(
        controlPaintOf(sent.items.first),
        paints
          ..circle()
          ..arc(color: const Color(0xFFFFFFFF).withValues(alpha: alpha)),
      );
    }, variant: TargetPlatformVariant.only(platform));
  }

  for (final (name, policy, kind) in [
    ('android', const MessageMediaPolicy.android(), PointerDeviceKind.touch),
    ('ios', const MessageMediaPolicy.ios(), PointerDeviceKind.touch),
    ('desktop', const MessageMediaPolicy.desktop(), PointerDeviceKind.mouse),
    (
      'web with a mouse',
      MessageMediaPolicy.web(platform: TargetPlatform.macOS),
      PointerDeviceKind.mouse,
    ),
  ]) {
    testWidgets('$name: a tap on an album item whose own upload finished '
        'while the album sends does nothing, on its picture or its check', (
      tester,
    ) async {
      final sent = await uploading(tester, policy: policy);
      tracked.drive(sent.keys.first, AssetTransfer.sent);
      await settle(tester);

      final cell = cellOf(sent.items.first);
      await tester.tapAt(
        tester.getRect(cell).topLeft + const Offset(12, 40),
        kind: kind,
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tapAt(tester.getCenter(cell), kind: kind);
      await tester.pump(const Duration(milliseconds: 500));

      expect(taps.opened, isEmpty);
      expect(tracked.cancels, isEmpty);
      expect(cellOf(sent.items.first), findsOneWidget);
    });
  }

  testWidgets('a tap on the control of an item that uploads cancels it, '
      'and opens no viewer', (tester) async {
    final sent = await uploading(tester);

    await tester.tapAt(
      tester.getCenter(
        find.descendant(
          of: cellOf(sent.items.last),
          matching: find.byType(MediaStatusControl),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(taps.opened, isEmpty);
    expect(tracked.cancels, [sent.keys.last]);
  });

  // The cells of [items] whose status control shows an upload's cross: a
  // control that draws nothing has no label.
  int crossesOn(List<MediaItemId> items) => [
    for (final item in items)
      if (find
          .descendant(
            of: cellOf(item),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics &&
                  widget.properties.label == 'Cancel upload',
            ),
          )
          .evaluate()
          .isNotEmpty)
        item,
  ].length;

  testWidgets('every queued item shows its cross and ring over its local '
      'picture from the start, and again after its value flips to none and '
      'back', (tester) async {
    await pump(tester);
    final sent = sendAlbum();
    for (final key in sent.keys) {
      tracked.drive(key, const AssetTransfer.waitingToSend(100));
    }
    await settle(tester);
    expect(
      crossesOn(sent.items),
      sent.items.length,
      reason: 'before the picture',
    );

    // Each item's local picture lands, final for its cell.
    for (final attempt in [...producer.attempts]) {
      if (attempt.isCancelled) continue;
      attempt
        ..advance(AssetStage.full)
        ..bestReached();
    }
    await settle(tester);
    expect(
      crossesOn(sent.items),
      sent.items.length,
      reason: 'over the picture',
    );

    // The item's preparation hands it to its upload queue.
    for (final key in sent.keys) {
      tracked.drive(key, AssetTransfer.none);
    }
    await tester.pump();
    for (final key in sent.keys) {
      tracked.drive(key, const AssetTransfer.waitingToSend(100));
    }
    await settle(tester);
    expect(crossesOn(sent.items), sent.items.length, reason: 'after the flip');
  });

  testWidgets('an item dropped by its cross leaves the bubble', (tester) async {
    await pump(tester);
    final sent = sendAlbum();
    await settle(tester);

    transfers.cancelUpload(transfers.jobs.single.id, '${sent.items.first}');
    await settle(tester);

    expect(cellOf(sent.items.first), findsNothing);
    expect(cellOf(sent.items.last), findsOneWidget);
  });
}
