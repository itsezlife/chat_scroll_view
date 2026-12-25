import 'dart:async';
import 'dart:io';

import 'package:chat_scroll_view_example/src/feature/packs/data/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

/// A bundle whose every read fails with [error].
final class _BrokenBundle extends CachingAssetBundle {
  _BrokenBundle(this.error);

  final Error error;

  @override
  Future<ByteData> load(String key) async => throw error;
}

/// The app bundle as the files under `assets/` on disk.
final class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final file = File(key);
    // What the platform bundle throws for a file it lacks.
    if (!file.existsSync()) throw FlutterError('Unable to load asset: $key');
    return ByteData.sublistView(await file.readAsBytes());
  }
}

FetchRequest _request(ContentDescriptor descriptor, {FetchPart? part}) =>
    FetchRequest(
      descriptor: descriptor.mediaDescriptor!,
      part: part ?? FetchPart.content,
      priority: AssetPriority.visible,
      cancellation: CancellationToken(),
    );

void main() {
  // The asset cache tells of a finished picture through the scheduler: with
  // no binding, a run of this file alone never hears of one.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every emoji of the pack has its file in the bundle', () {
    for (final item in AnimatedEmojiPack.emoji) {
      expect(
        File('assets/animated_emoji/${item.code}.webp').existsSync(),
        isTrue,
        reason: '${item.code} is listed; run tool/fetch_noto_animated_emoji.py',
      );
    }
    expect(File('assets/animated_emoji/LICENSE.md').existsSync(), isTrue);
  });

  group('the sticker of a unicode emoji', () {
    test('is its animated document', () {
      final thumbsUp = AnimatedEmojiPack.emoji.singleWhere(
        (item) => item.code == '1f44d',
      );

      expect(
        AnimatedEmojiPack.stickerFor(const ContentKey.unicode('\u{1F44D}')),
        thumbsUp.key,
      );
    });

    test('is found with or without the variation selector', () {
      final heart = AnimatedEmojiPack.emoji.singleWhere(
        (item) => item.code == '2764_fe0f',
      );

      expect(
        AnimatedEmojiPack.stickerFor(const ContentKey.unicode('\u2764')),
        heart.key,
      );
      expect(
        AnimatedEmojiPack.stickerFor(const ContentKey.unicode('\u2764\uFE0F')),
        heart.key,
      );
    });

    test('is none for an emoji the pack lacks, and for other content', () {
      expect(
        AnimatedEmojiPack.stickerFor(const ContentKey.unicode('\u{1F9A5}')),
        isNull,
      );
      expect(
        AnimatedEmojiPack.stickerFor(const ContentKey.document('5368')),
        isNull,
      );
    });
  });

  test('every emoji is its own content and reads as its unicode emoji', () {
    final keys = {for (final item in AnimatedEmojiPack.emoji) item.key};
    expect(keys, hasLength(AnimatedEmojiPack.emoji.length));
    expect(AnimatedEmojiPack.of(const ContentKey.document('other')), isNull);
    final heart = AnimatedEmojiPack.emoji.singleWhere(
      (item) => item.code == '2764_fe0f',
    );
    expect(heart.sequence, '❤️');
    expect(AnimatedEmojiPack.of(heart.key), same(heart));
  });

  test('the source lists the pack loaded, every item described', () {
    final source = AnimatedEmojiPack.source();
    addTearDown(source.dispose);

    final collection = source.collections.value.single;
    expect(collection.id, AnimatedEmojiPack.id);
    final contents = collection.contents as CollectionContents$Loaded;
    expect([
      for (final item in contents.items) item.descriptor,
    ], AnimatedEmojiPack.descriptors.toList());
    expect(contents.nextPageToken, isNull);
  });

  test('the resolver describes the pack\'s emoji and nothing else', () async {
    final rocket = AnimatedEmojiPack.emoji.last;

    final found = await BundledPacks.resolver().resolve([
      rocket.key,
      const ContentKey.document('other'),
    ]);

    expect(found, {rocket.key: rocket.descriptor});
  });

  group('the fetcher', () {
    final fetcher = BundledPacks.fetcher(_DiskBundle());

    test('reads an emoji of the pack from the bundle', () async {
      final item = AnimatedEmojiPack.emoji.first;

      final content = await fetcher.fetch(_request(item.descriptor));

      expect(
        (content as FetchedBytes).bytes,
        File('assets/animated_emoji/${item.code}.webp').readAsBytesSync(),
      );
    });

    test('fails a file the bundle lacks for good, and lets a bundle that '
        'breaks report its own error', () async {
      final heart = AnimatedEmojiPack.emoji.first.descriptor;

      await expectLater(
        BundledPacks.fetcher(
          _BrokenBundle(FlutterError('Unable to load asset')),
        ).fetch(_request(heart)),
        throwsA(
          isA<FetchFailure>().having(
            (failure) => failure.kind,
            'kind',
            AssetFailureKind.permanent,
          ),
        ),
      );
      await expectLater(
        BundledPacks.fetcher(
          _BrokenBundle(StateError('a bug')),
        ).fetch(_request(heart)),
        throwsA(isA<StateError>()),
      );
    });

    test('fails content that is not the pack\'s, for good', () async {
      const other = ContentDescriptor(key: ContentKey.document('other'));

      await expectLater(
        fetcher.fetch(_request(other)),
        throwsA(
          isA<FetchFailure>().having(
            (failure) => failure.kind,
            'kind',
            AssetFailureKind.permanent,
          ),
        ),
      );
    });
  });

  test('an emoji of the pack plays through the pipeline', () async {
    final pipeline = AssetPipeline(
      fetcher: BundledPacks.fetcher(_DiskBundle()),
      decoders: DecoderRegistry()
        ..register(MediaKind.animatedImage, const ImageCodecDecoder()),
    );
    for (final descriptor in AnimatedEmojiPack.descriptors) {
      pipeline.know(descriptor.mediaDescriptor!);
    }
    // No scheduler in a plain test: the clock ticks by hand.
    final scope = ContentAssetScope.withMedia(
      producer: pipeline,
      clock: PlaybackClock(ticks: ManualPlaybackTickSource()),
    );
    addTearDown(() {
      scope.dispose();
      pipeline.dispose();
    });

    final binding = scope.attach(
      AnimatedEmojiPack.emoji.first.key,
      const AssetSpec(pixelWidth: 96, pixelHeight: 96),
      const AssetProfile(animate: true),
    );
    addTearDown(binding.detach);
    final full = Completer<void>();
    binding.addListener(() {
      if (binding.readiness.stage == AssetStage.full && !full.isCompleted) {
        full.complete();
      }
    });
    await full.future.timeout(const Duration(seconds: 10));

    expect(binding.paintable.isAnimated, isTrue);
    expect(binding.isPlaying, isTrue);
    expect(binding.lastError, isNull);
  });
}
