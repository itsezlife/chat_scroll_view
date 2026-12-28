/// The account's packs at a launch: with a server that is late or fails, the
/// app starts, and shows what the device holds of them.
///
/// **Seam:** `$initializeDependencies` over the in-process server, each of
/// whose requests a test slows or fails.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_dependencies.dart';

const _work = "the account's packs";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Dependencies> launch(
    FakeKeyValueStore storage, {
    Duration latency = Duration.zero,
    Map<ChatServerRequest, String> refusals = const {},
  }) async {
    final dependencies = await createTestDependencies(
      storage: storage,
      serverLatency: latency,
      serverRefusals: refusals,
    );
    addTearDown(dependencies.dispose);
    return dependencies;
  }

  // The loaded packs of a page, by title.
  List<String?> packsOf(CollectionSource source) => [
    for (final Collection(:id, :metadata, :contents)
        in source.collections.value)
      if (id is CollectionId$Set && contents is CollectionContents$Loaded)
        metadata.title,
  ];

  final star = LottieStickerPack.stickers.first;
  const thumb = ContentKey.unicode('\u{1F44D}');

  test('a first launch asks the server for them', () async {
    final dependencies = await launch(FakeKeyValueStore());
    await dependencies.startedWork[_work];
    final panel = dependencies.panel;
    expect(packsOf(panel.media.stickers), [
      LottieStickerPack.title,
      StaticStickerPack.title,
      VideoStickerPack.title,
    ]);
    expect(packsOf(panel.emoji.collections), contains(AnimatedEmojiPack.title));
    expect(panel.describe(star.key), star.descriptor);
    expect(panel.known.animatedOf(thumb), AnimatedEmojiPack.stickerFor(thumb));
  });

  for (final (how, latency, refusals) in [
    (
      'is an hour away',
      const Duration(hours: 1),
      <ChatServerRequest, String>{},
    ),
    (
      'fails',
      Duration.zero,
      {for (final request in ChatServerRequest.values) request: 'not_now'},
    ),
  ]) {
    test('the next launch has them all before the first frame though the '
        'server $how', () async {
      final storage = FakeKeyValueStore();
      final first = await launch(storage);
      await first.startedWork[_work];
      await pumpEventQueue();
      final shown = packsOf(first.panel.media.stickers);

      final panel = (await launch(
        storage,
        latency: latency,
        refusals: refusals,
      )).panel;
      expect(packsOf(panel.media.stickers), shown);
      expect(shown, isNotEmpty);
      expect(
        packsOf(panel.emoji.collections),
        contains(AnimatedEmojiPack.title),
      );
      expect(panel.describe(star.key), star.descriptor);
      expect(panel.known.animatedOf(thumb), isNotNull);
      expect(panel.known.noticeStickers, isNotNull);
    });

    test('a first launch starts though the server $how', () async {
      final panel = (await launch(
        FakeKeyValueStore(),
        latency: latency,
        refusals: refusals,
      )).panel;
      await pumpEventQueue();
      expect(packsOf(panel.media.stickers), isEmpty);
      final Collection(:contents) = panel.media.stickers.collections.value.last;
      expect(
        contents,
        how == 'fails'
            ? isA<CollectionContents$Failed>()
            : isA<CollectionContents$Loading>(),
      );
      expect(panel.known.animatedOf(thumb), isNull);
    });
  }
}
