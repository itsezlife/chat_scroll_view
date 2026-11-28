/// The media of the user's own outgoing messages, before the server has
/// them: each item's key names it one-to-one as a content key (so a cell
/// reads its upload by it), and its picture is fetched from where the item
/// came from (a library asset, a capture, a file).
///
/// **Seam:** `DemoOutgoingMedia`'s keys and its fetch route over a
/// recording fetcher.
library;

import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_payload.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';

final class _Recording implements ContentFetcher {
  final List<FetchRequest> requests = [];

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    requests.add(request);
    return const FetchedContent.file('/elsewhere');
  }

  @override
  bool needsDownload(MediaKey key) => true;
}

FetchRequest _request(MediaKey key, {FetchPart part = FetchPart.content}) =>
    FetchRequest(
      descriptor: MediaDescriptor(
        key: key,
        kind: MediaKind.still,
        dimensions: const MediaDimensions(4, 3),
        thumbnail: switch (part) {
          FetchPart.thumbnail => const MediaThumbnailRef('outgoing'),
          FetchPart.content => null,
        },
      ),
      part: part,
      priority: AssetPriority.visible,
      cancellation: CancellationToken(),
    );

void main() {
  late DemoOutgoingMedia media;
  late _Recording otherwise;
  late ContentFetcher route;

  setUp(() {
    media = DemoOutgoingMedia();
    otherwise = _Recording();
    route = media.route(otherwise);
  });

  test('a minted key is new each time and names its content key back', () {
    final a = media.mint();
    final b = media.mint();

    expect(a, isNot(b));
    expect(DemoOutgoingMedia.isOutgoing(a), isTrue);
    expect(a.contentKey, isNotNull);
    expect(a.contentKey!.mediaKey, a);
  });

  test('an item from a key is fetched as that key', () async {
    final key = media.mint();
    final capture = MediaKey.local('00000000-0000-4000-8000-000000000001');
    media.know(key, DemoOutgoingSource.key(capture));

    await route.fetch(_request(key));

    expect(otherwise.requests.single.descriptor.key, capture);
    expect(
      otherwise.requests.single.descriptor.dimensions,
      const MediaDimensions(4, 3),
    );
  });

  test('an item from a file is read from it, its thumbnail asked on', () async {
    final key = media.mint();
    media.know(key, const DemoOutgoingSource.file('/picked/photo.jpg'));

    final content = await route.fetch(_request(key));
    expect(content, isA<FetchedContent>());
    expect(otherwise.requests, isEmpty);
    expect(route.needsDownload(key), isFalse);
  });

  test('an outgoing key nothing is known for fails for good', () async {
    final key = media.mint();

    await expectLater(route.fetch(_request(key)), throwsA(isA<FetchFailure>()));
    expect(otherwise.requests, isEmpty);
  });

  test('any other key goes on', () async {
    const other = MediaKey.remote('server-1');

    await route.fetch(_request(other));

    expect(otherwise.requests.single.descriptor.key, other);
    expect(route.needsDownload(other), isTrue);
  });

  test('a source reads back from its stored form', () {
    const file = DemoOutgoingSource.file('/a b/c.jpg');
    final key = DemoOutgoingSource.key(
      MediaKey.local('00000000-0000-4000-8000-000000000002'),
    );

    expect(DemoOutgoingSource.parse(file.encoded), file);
    expect(DemoOutgoingSource.parse(key.encoded), key);
    expect(() => DemoOutgoingSource.parse('nope'), throwsFormatException);
  });

  group('the picture shows while the item sends', () {
    test("an outgoing item's cell asks its thumbnail: its descriptor names "
        'one', () {
      final key = media.mint();
      final item = DemoOutgoingItem(
        mediaKey: key,
        kind: MediaItemKind.video,
        width: 1920,
        height: 1080,
        source: DemoOutgoingSource.key(LibraryKeysForTest.asset),
      );

      final descriptor = item
          .toMediaItem(id: const MediaItemId('i'), localKey: key.contentKey!)
          .descriptor;

      expect(descriptor.thumbnail, isNotNull);
      expect(descriptor.mediaDescriptor?.thumbnail, isNotNull);
    });

    test(
      "a prepared thumbnail is served at once, the source's never asked",
      () async {
        final key = media.mint();
        final poster = Uint8List.fromList([0xFF, 0xD8, 1, 2]);
        media.know(
          key,
          DemoOutgoingSource.key(LibraryKeysForTest.asset),
          thumbnail: poster,
        );

        final content = await route.fetch(
          _request(key, part: FetchPart.thumbnail),
        );

        expect(content, isA<FetchedContent>());
        expect(otherwise.requests, isEmpty);
      },
    );

    test("without one, a key item's thumbnail is its source's", () async {
      final key = media.mint();
      media.know(key, DemoOutgoingSource.key(LibraryKeysForTest.asset));

      await route.fetch(_request(key, part: FetchPart.thumbnail));

      expect(otherwise.requests.single.part, FetchPart.thumbnail);
      expect(
        otherwise.requests.single.descriptor.key,
        LibraryKeysForTest.asset,
      );
    });
  });

  group('the viewer plays an outgoing video', () {
    Uri otherUri(MediaKey key) => Uri.file('/other/${key.hashCode}');
    Future<List<PlayerSource>> others(MediaKey key) async => [
      PlayerSource.local(otherUri(key)),
    ];

    test("a key item plays as its source's key", () async {
      final key = media.mint();
      media.know(key, DemoOutgoingSource.key(LibraryKeysForTest.asset));

      final sources = await media.players(others)(key);

      expect(sources.single.request.url, otherUri(LibraryKeysForTest.asset));
    });

    test('a file item plays its file in place', () async {
      final key = media.mint();
      media.know(key, const DemoOutgoingSource.file('/picked/clip.mp4'));

      final sources = await media.players(others)(key);

      expect(sources.single.request.url, Uri.file('/picked/clip.mp4'));
    });

    test('any other key goes on, an unknown outgoing one has none', () async {
      const other = MediaKey.remote('server-1');

      expect(
        (await media.players(others)(other)).single.request.url,
        otherUri(other),
      );
      expect(await media.players(others)(media.mint()), isEmpty);
    });
  });
}

abstract final class LibraryKeysForTest {
  static final MediaKey asset = MediaKey.local(
    '00000000-0000-4000-8000-0000000000aa',
  );
}
