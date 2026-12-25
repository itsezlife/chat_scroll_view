/// An outgoing album's pictures fill their mosaic slots: each item's
/// picture is painted over its whole slot (cropped to cover it), and the
/// slots tile the media, so no bubble colour shows between or beside them.
///
/// **Seam:** `MessageBubble` rows of a mounted `ChatScrollView` over a
/// chat bound to a `AppOutbox` whose items are routed by the app's
/// `OutgoingMedia`, drawn by an `AssetPipeline` with the real image
/// codec; the pictures are read where the cells paint them.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/animated_emoji_pack.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/testing.dart' show FakeLinkPreviewResolver;
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/test_l10n.dart';
import '../../../support/test_outbox.dart';

/// The device's library as a fetcher: each asset's picture (its thumbnail
/// and its content alike) is a PNG of the asset's own proportion.
final class _Library implements ContentFetcher {
  _Library(this.pngs);

  final Map<String, Uint8List> pngs;

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    final encoded = request.descriptor.key.encoded;
    for (final MapEntry(:key, :value) in pngs.entries) {
      if (encoded.contains(key)) return FetchedContent.bytes(value);
    }
    throw const FetchFailure.permanent('no such asset');
  }

  @override
  bool needsDownload(MediaKey key) => false;
}

void main() {
  const chat = ChatId('c1');

  AttachItem item(String id, AttachKind kind, int width, int height) =>
      AttachItem(
        id: AttachItemId(id),
        source: AttachSource.library(id),
        kind: kind,
        facts: AttachFacts(
          dimensions: AttachDimensions(width, height),
          duration: kind == AttachKind.video
              ? const Duration(seconds: 22)
              : null,
        ),
      );

  final albums = [
    (
      'a portrait video, a portrait screenshot and a landscape photo',
      [
        item('portrait-video', AttachKind.video, 1080, 1920),
        item('screenshot', AttachKind.photo, 1080, 2340),
        item('landscape', AttachKind.photo, 1920, 1080),
      ],
    ),
    // The recording's: two screen recordings and a screenshot, all as tall
    // as the screen, whose stack is narrower than the line.
    (
      'two screen recordings and a screenshot',
      [
        item('recording-a', AttachKind.video, 1080, 2340),
        item('recording-b', AttachKind.video, 1080, 2340),
        item('screenshot', AttachKind.photo, 1080, 2340),
      ],
    ),
  ];

  Future<Uint8List> png(int width, int height) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = const Color(0xFF336699),
    );
    final image = await recorder.endRecording().toImage(width, height);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  for (final (name, policy) in [
    ('android', const MessageMediaPolicy.android()),
    ('ios', const MessageMediaPolicy.ios()),
    ('desktop', const MessageMediaPolicy.desktop()),
  ]) {
    for (final (albumName, album) in albums) {
      testWidgets('$name: a sending album of $albumName paints each '
          'picture over its whole slot, and the slots tile the bubble', (
        tester,
      ) async {
        final pngs = await tester.runAsync(
          () async => {
            for (final item in album)
              item.id.value: await png(
                item.facts.dimensions!.width ~/ 10,
                item.facts.dimensions!.height ~/ 10,
              ),
          },
        );
        late final AssetPipeline known;
        final media = OutgoingMedia(
          know: (descriptor) => known.know(descriptor),
        );
        final pipeline = known = AssetPipeline(
          fetcher: media.route(_Library(pngs!)),
          decoders: DecoderRegistry()
            ..register(MediaKind.still, const ImageCodecDecoder())
            // A video's picture is its poster, a still.
            ..register(MediaKind.video, const ImageCodecDecoder()),
        );
        final tracked = FakeTrackedTransfers();
        final scope = ContentAssetScope.withMedia(
          producer: pipeline,
          tracked: tracked,
        );
        final emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
        final state = MessageMediaState();
        final demo = TestOutbox.over(
          FakeOutboxTransfers(),
          server: ChatServer$Fake(peerDelay: Duration.zero),
          media: media,
          latency: AccountMessages$Fake.defaultLatency,
        );
        final bound = demo.chat(chat);
        final source = GeneratedChatDataSource(messageCount: 3);
        await tester.runAsync(() => bound.bind(source).restore());
        final host = MessageMediaBinding(
          chatId: chat,
          resolver: FakeLinkPreviewResolver(),
          policy: policy,
        );
        final body = MessageBodyContext(
          documents: BundledDocuments.document,
          stickerFor: AnimatedEmojiPack.stickerFor,
          assets: scope,
          policy: emoji,
          media: host,
        );
        final selection = ChatSelectionController(chatId: chat);
        final controller = ChatScrollController();
        tester.view
          ..physicalSize = const Size(412, 2000)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => ChromeThemeScope(
              palette: const ChromePalette.dark(),
              child: ChromeStringsScope(
                strings: TestL10n.chrome,
                child: child!,
              ),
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
                            isOutgoing: message.isFrom(
                              AccountSession$Fake.me.id,
                            ),
                            message: message,
                            selection: selection,
                            host: body,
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
        final message = bound
            .sendPlanned(
              [PlannedSend.group(album, form: SendForm.media)],
              bodies: [''],
            )
            .single!;
        for (final item in message.items) {
          tracked.drive(
            item.localKey.mediaKey,
            const AssetTransfer.sending(10, 100),
          );
        }
        // The fetches and the real decodes, frame by frame.
        for (var i = 0; i < 100; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }

        final view = tester.getRect(find.byType(MessageMediaView));
        final slots = <Rect>[];
        for (final item in message.items) {
          final cell = find.byKey(ValueKey(item.id));
          expect(cell, findsOneWidget);
          final slot = tester.getRect(cell);
          slots.add(slot);

          // The picture (not the blurred bars under a whole fit), painted
          // alone at the origin: the rects come back in its own coordinates.
          final picture = find.descendant(
            of: find.descendant(
              of: cell,
              matching: find.byKey(const ValueKey('picture')),
            ),
            matching: find.byType(AssetView),
          );
          final box = tester.renderObject<RenderBox>(picture.first);
          final origin = box.localToGlobal(Offset.zero);
          final drawn = <Rect>[];
          expect(
            box,
            paints..everything((method, arguments) {
              if (method == #drawImageRect) {
                drawn.add((arguments[2] as Rect).shift(origin));
              }
              return true;
            }),
          );
          expect(drawn, isNotEmpty, reason: '${item.id} paints no picture');
          expect(
            drawn.last,
            rectMoreOrLessEquals(slot, epsilon: 0.5),
            reason: '${item.id} picture vs its slot',
          );
        }

        // The slots tile the media: none overlaps another, together they
        // reach every edge, and only the seams between them are left.
        for (final (index, slot) in slots.indexed) {
          for (final other in slots.skip(index + 1)) {
            expect(
              slot.intersect(other).isEmpty,
              isTrue,
              reason: '$slot $other',
            );
          }
        }
        final union = slots.reduce((a, b) => a.expandToInclude(b));
        expect(union, rectMoreOrLessEquals(view, epsilon: 0.5));
        var area = 0.0;
        for (final slot in slots) {
          area += slot.width * slot.height;
        }
        expect(area / (view.width * view.height), greaterThan(0.97));
        // And the media spans the bubble, less its inset a side.
        final bubble = tester.getRect(find.byType(ChatMessageSurfaceBounds));
        final inset = policy.corners.bubbleInset;
        expect(view.left - bubble.left, moreOrLessEquals(inset, epsilon: 0.5));
        expect(
          bubble.right - view.right,
          moreOrLessEquals(inset, epsilon: 0.5),
        );

        scope.dispose();
        pipeline.dispose();
        await tester.runAsync(demo.dispose);
        emoji.dispose();
        state.dispose();
        host.dispose();
        selection.dispose();
        controller.dispose();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(minutes: 1));
      });
    }
  }
}
