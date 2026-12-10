import 'dart:async';
import 'dart:typed_data';

import 'package:chat_ui/chat_ui.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'chat_list_support.dart';

void main() {
  // A photo as its message describes it: its form, its size and the small
  // preview the message carries.
  ContentDescriptor photo(String id) => ContentDescriptor(
    key: ContentKey.document('photo:$id'),
    mediaForm: MediaForm.still,
    size: const ContentSize(1280, 853),
    preview: ContentPreview.raster(Uint8List.fromList(const [255, 216, 1])),
  );

  ChatSummary photoChat(int n, List<ContentDescriptor> photos, {int ago = 1}) =>
      chat(
        n,
        ago: ago,
        content: MessagePreview(
          kind: MessagePreviewKind.photo,
          count: photos.length,
          thumbs: [for (final photo in photos) MessagePreviewThumb.of(photo)],
        ),
      );

  final preset = ChatListPreviewText.thumbPreset(3);

  group('ChatListMediaWarmup', () {
    late FakeAssetProducer producer;
    late ContentAssetScope scope;

    setUp(() {
      producer = FakeAssetProducer();
      scope = ContentAssetScope.withMedia(producer: producer);
      addTearDown(scope.dispose);
    });

    List<MediaKey> asked() => [
      for (final attempt in producer.attempts) attempt.request.key,
    ];

    test("tells the pipeline each thumb's descriptor and warms its picture "
        "at the row thumb's size, at preload priority", () {
      final warmup = ChatListMediaWarmup(scope: scope, preset: preset);
      addTearDown(warmup.dispose);
      final a = photo('a');
      final b = photo('b');

      warmup.update([
        photoChat(1, [a, b]),
        chat(2),
      ]);

      expect(producer.known, [a.mediaDescriptor, b.mediaDescriptor]);
      expect(asked(), [a.key.mediaKey, b.key.mediaKey]);
      for (final attempt in producer.attempts) {
        expect(attempt.request.spec, preset.spec);
        expect(attempt.demand.priority, AssetPriority.preload);
        expect(attempt.demand.preloadStage, AssetPreloadStage.firstFrame);
      }
    });

    test('warms a top message once, however often the list changes', () {
      final warmup = ChatListMediaWarmup(scope: scope, preset: preset);
      addTearDown(warmup.dispose);
      final list = [
        photoChat(1, [photo('a')]),
        chat(2),
      ];

      warmup
        ..update(list)
        ..update(list)
        ..update([...list.reversed]);

      expect(asked(), [photo('a').key.mediaKey]);
      expect(producer.known, hasLength(1));
    });

    test('a new top message is warmed and the old one given back', () {
      final warmup = ChatListMediaWarmup(scope: scope, preset: preset);
      addTearDown(warmup.dispose);

      warmup.update([
        photoChat(1, [photo('a')]),
      ]);
      warmup.update([
        photoChat(1, [photo('b')]),
      ]);

      expect(asked(), [photo('a').key.mediaKey, photo('b').key.mediaKey]);
      expect(producer.attempts.first.isCancelled, isTrue);
      expect(producer.attempts.last.isCancelled, isFalse);
    });

    test('warms only the first chats of the list', () {
      final warmup = ChatListMediaWarmup(
        scope: scope,
        preset: preset,
        count: 2,
      );
      addTearDown(warmup.dispose);

      warmup.update([
        for (var n = 1; n <= 4; n++) photoChat(n, [photo('$n')]),
      ]);
      expect(asked(), [photo('1').key.mediaKey, photo('2').key.mediaKey]);

      // Chat 2 falls below the first two: its warm-up is given back.
      warmup.update([
        photoChat(3, [photo('3')]),
        photoChat(1, [photo('1')]),
        photoChat(2, [photo('2')]),
      ]);
      expect(asked().last, photo('3').key.mediaKey);
      expect(producer.attempts[1].isCancelled, isTrue);
    });

    test('a thumb kept without its descriptor is warmed by its key', () {
      final warmup = ChatListMediaWarmup(scope: scope, preset: preset);
      addTearDown(warmup.dispose);
      const key = ContentKey.document('photo:old');

      warmup.update([
        chat(
          1,
          content: const MessagePreview(
            kind: MessagePreviewKind.photo,
            thumbs: [MessagePreviewThumb(key)],
          ),
        ),
      ]);

      expect(producer.known, isEmpty);
      expect(asked(), [key.mediaKey]);
    });

    test('dispose gives every warm-up back', () {
      ChatListMediaWarmup(scope: scope, preset: preset)
        ..update([
          photoChat(1, [photo('a')]),
        ])
        ..dispose();

      expect(producer.attempts.single.isCancelled, isTrue);
    });
  });

  group('the list', () {
    late FakeAssetProducer producer;
    late ContentAssetScope scope;

    setUp(() {
      producer = FakeAssetProducer();
      scope = ContentAssetScope.withMedia(producer: producer);
      addTearDown(scope.dispose);
    });

    Future<ChatListRig> pumpList(
      WidgetTester tester,
      List<ChatSummary> cached, {
      Widget? beside,
    }) async {
      final rig = await ChatListRig.create(cached: cached);
      addTearDown(rig.dispose);
      unawaited(rig.data.load());
      await tester.pumpWidget(
        chatListHost(
          ContentAssetProvider(
            scope: scope,
            child: Column(
              children: [
                Expanded(
                  child: ChatListView(
                    dataSource: rig.data,
                    controller: rig.controller,
                    now: () => chatListNow,
                  ),
                ),
                ?beside,
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      return rig;
    }

    testWidgets('a row draws its thumb in its first frame from the '
        "summary's data alone, no chat opened", (tester) async {
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetDevicePixelRatio);
      final a = photo('a');
      // The pipeline answers a decoded preview inside the attempt, as it
      // does for content whose preview it holds.
      final shown = <FakeAssetPaintable>[];
      producer.onProduce = (attempt) =>
          shown.add(attempt.advance(AssetStage.preview));

      await pumpList(tester, [
        photoChat(1, [a]),
      ]);

      // The row is drawn from the summary: the pipeline was told what the
      // item is by it, and the row's thumb is the warmed entry, painted.
      expect(producer.known, contains(a.mediaDescriptor));
      expect(producer.attempts, hasLength(1));
      expect(producer.attempts.single.request.spec, preset.spec);
      expect(scope.isAttached(a.key, preset.spec), isTrue);
      expect(shown.single.paints, isNotEmpty);
      expect(
        shown.single.paints.last.rect.size,
        const Size.square(ChatListPreviewText.thumbSize),
      );
    });

    testWidgets("opening the chat finds the warmed picture: the row's entry "
        'is the warm-up\'s, and the chat\'s cell draws it while its own '
        'decode runs', (tester) async {
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetDevicePixelRatio);
      final a = photo('a');
      await pumpList(tester, [
        photoChat(1, [a]),
      ]);
      final warmed = producer.attempts.single.advance(AssetStage.full);
      producer.attempts.single.bestReached();
      await tester.pump();
      expect(producer.attempts, hasLength(1));

      // The chat's cell of the same item, at its own size.
      final chatPreset = ContentAssetPresets.messagePicture(
        size: const Size(260, 173),
        devicePixelRatio: 3,
      );
      await pumpList(
        tester,
        [
          photoChat(1, [a]),
        ],
        beside: SizedBox(
          width: 260,
          height: 173,
          child: ContentAssetView(content: a.key, preset: chatPreset),
        ),
      );

      final chatAttempts = [
        for (final attempt in producer.attempts)
          if (attempt.request.spec == chatPreset.spec) attempt,
      ];
      // One attempt of the chat's own size, beside the warmed one, which
      // stays the row's; the chat draws the warmed picture meanwhile.
      expect(chatAttempts, hasLength(1));
      expect([
        for (final attempt in producer.attempts)
          if (attempt.request.spec == preset.spec) attempt,
      ], hasLength(1));
      expect(
        warmed.paints.map((paint) => paint.rect.size),
        contains(const Size(260, 173)),
      );
    });
  });
}
