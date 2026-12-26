/// The files the account's server keeps, as the asset pipeline and a player
/// read them.
///
/// **Seam:** `LibraryFiles` over a bytes store in memory or in a folder, and a
/// server a test slows, cuts off or makes refuse.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/frame_counter_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/library_files.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx_core/mpx_core.dart';

import '../../../support/test_library.dart';

final BundledItem _sticker = LottieStickerPack.stickers.first;
final BundledItem _clip = VideoStickerPack.clips.first;

/// A file no bundle holds, long enough for several parts.
final Uint8List _long = Uint8List.fromList([
  for (var i = 0; i < 3 * 1024 * 1024; i++) (i * 31 + (i >> 9)) & 0xFF,
]);
const ContentDescriptor _longFile = ContentDescriptor(
  key: ContentKey.document('long'),
  mediaForm: MediaForm.video,
  mimeType: 'video/mp4',
);

FetchRequest _request(
  ContentDescriptor content, {
  FetchPart part = FetchPart.content,
  void Function(int received, int? total)? onProgress,
}) => FetchRequest(
  descriptor: content.mediaDescriptor!,
  part: part,
  priority: AssetPriority.visible,
  cancellation: CancellationToken(),
  onProgress: onProgress ?? (_, _) {},
);

Future<Uint8List> _bytesOf(Future<FetchedContent> fetch) async {
  final content = await fetch;
  try {
    return switch (content) {
      FetchedBytes(:final bytes) => bytes,
      FetchedFile(:final path) => await File(path).readAsBytes(),
      FetchedRanged() => fail('not whole'),
    };
  } finally {
    content.release();
  }
}

Future<Uint8List> _bundled(BundledItem item) async =>
    (await rootBundle.load(item.assetPath)).buffer.asUint8List();

Matcher _failsFor(AssetFailureKind kind) => throwsA(
  isA<FetchFailure>().having((failure) => failure.kind, 'kind', kind),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<IBytesStore> onDisk() async {
    final folder = await Directory.systemTemp.createTemp('library-files-');
    addTearDown(() => folder.delete(recursive: true));
    return BytesCache.open(
      directory: folder.path,
      diagnostics: const BytesDiagnostics.silent(),
    );
  }

  LibraryFiles over(IBytesStore store, AskLibraryFile ask) {
    final files = LibraryFiles(store: store, ask: ask);
    addTearDown(files.close);
    return files;
  }

  for (final (name, open) in [
    ('in memory', () async => MemoryBytesCache()),
    ('in a folder', onDisk),
  ]) {
    group('kept $name:', () {
      late IBytesStore store;
      late TestLibrary server;
      late LibraryFiles files;

      setUp(() async {
        store = await open();
        addTearDown(store.close);
        server = TestLibrary(content: BundledPacks.items);
        files = over(store, server.library.file);
      });

      test('a file is downloaded once, and read from the device after that, '
          'the server cut off or another run', () async {
        final wanted = await _bundled(_sticker);
        final key = _sticker.key.mediaKey;
        expect(files.fetcher.needsDownload(key), isTrue);
        expect(
          await _bytesOf(files.fetcher.fetch(_request(_sticker.descriptor))),
          wanted,
        );
        expect(server.asked, 1);
        expect(files.fetcher.needsDownload(key), isFalse);

        server.cut = true;
        final later = over(store, server.library.file);
        for (final files in [files, later]) {
          expect(
            await _bytesOf(files.fetcher.fetch(_request(_sticker.descriptor))),
            wanted,
          );
        }
        expect(server.asked, 1);
      });

      test('two who want a file at once share one download', () async {
        final wanted = await _bundled(_sticker);
        final both = await Future.wait([
          for (var i = 0; i < 2; i++)
            _bytesOf(files.fetcher.fetch(_request(_sticker.descriptor))),
        ]);
        expect(both, [wanted, wanted]);
        expect(server.asked, 1);
      });

      test('a slow server is waited for', () async {
        server.latency = const Duration(milliseconds: 20);
        var came = false;
        final fetch = _bytesOf(
          files.fetcher.fetch(_request(_sticker.descriptor)),
        ).whenComplete(() => came = true);
        await pumpEventQueue();
        expect(came, isFalse);
        expect(await fetch, await _bundled(_sticker));
      });

      test('a server cut off fails it for now, one that refuses for good; '
          'asked again it comes', () async {
        Future<FetchedContent> fetch() =>
            files.fetcher.fetch(_request(_sticker.descriptor));

        server.cut = true;
        await expectLater(fetch(), _failsFor(AssetFailureKind.transient));
        server
          ..cut = false
          ..failing = true;
        await expectLater(fetch(), _failsFor(AssetFailureKind.permanent));
        expect(files.fetcher.needsDownload(_sticker.key.mediaKey), isTrue);

        server.failing = false;
        expect(await _bytesOf(fetch()), await _bundled(_sticker));
      });

      test('what the server has no file of fails for good, a thumbnail among '
          'it', () async {
        final permanent = _failsFor(AssetFailureKind.permanent);
        const unknown = ContentDescriptor(
          key: ContentKey.document('unheard-of'),
          mediaForm: MediaForm.still,
        );
        await expectLater(files.fetcher.fetch(_request(unknown)), permanent);
        final asked = server.asked;
        await expectLater(
          files.fetcher.fetch(
            _request(_sticker.descriptor, part: FetchPart.thumbnail),
          ),
          permanent,
        );
        expect(server.asked, asked);
      });
    });
  }

  test('a long file comes in parts, says how far it is, and goes on from what '
      'came when it was cut off', () async {
    final store = await onDisk();
    addTearDown(store.close);
    final asked = <(int, int?)>[];
    var answers = 2;
    final files = over(store, (key, {start = 0, end}) async {
      if (answers-- <= 0) throw const AccountLibraryUnreachable();
      asked.add((start, end));
      final to = end == null || end > _long.length ? _long.length : end;
      return LibraryFilePart(
        Uint8List.sublistView(_long, start, to),
        start: start,
        length: _long.length,
      );
    });

    await expectLater(
      files.fetcher.fetch(_request(_longFile)),
      _failsFor(AssetFailureKind.transient),
    );
    final came = asked.length;
    expect(came, greaterThan(0));

    answers = 100;
    final progress = <(int, int?)>[];
    final bytes = await _bytesOf(
      files.fetcher.fetch(
        _request(
          _longFile,
          onProgress: (received, total) => progress.add((received, total)),
        ),
      ),
    );
    expect(bytes, _long);
    // Each byte once, over both tries.
    final starts = [for (final (start, _) in asked) start];
    expect(starts.toSet(), hasLength(starts.length));
    expect(progress.length, greaterThan(1));
    expect(progress.last, (_long.length, _long.length));
  });

  group('a player', () {
    test('plays a clip through the store, by range: what the fetcher kept is '
        'what it reads', () async {
      final store = await onDisk();
      addTearDown(store.close);
      final server = TestLibrary(content: BundledPacks.items);
      final files = over(store, server.library.file);

      final source = files.playerSourcesOf(_clip.descriptor).single;
      final resource = await files.ranged.open(source.request);
      await resource.ensure(const ByteRange(0));
      expect(await File(resource.path).readAsBytes(), await _bundled(_clip));
      await resource.close();
      final asked = server.asked;
      expect(files.fetcher.needsDownload(_clip.key.mediaKey), isFalse);
      await _bytesOf(files.fetcher.fetch(_request(_clip.descriptor)));
      expect(server.asked, asked);
    });

    test('plays a voice, music and a round video the same way, and is told '
        'what each is', () async {
      final store = await onDisk();
      addTearDown(store.close);
      final server = TestLibrary(files: BundledSounds.all);
      final files = over(store, server.library.file);

      for (final sound in BundledSounds.all) {
        final source = files.playerSourcesOf(sound.descriptor).single;
        expect(source.mimeType, sound.descriptor.mimeType);
        final resource = await files.ranged.open(source.request);
        await resource.ensure(const ByteRange(0));
        expect(await File(resource.path).readAsBytes(), await _bundled(sound));
        await resource.close();
      }
    });

    test('has nothing to play of a sticker or a GIF, nor over a store with no '
        'ranges', () async {
      final store = await onDisk();
      addTearDown(store.close);
      final memory = MemoryBytesCache();
      addTearDown(memory.close);
      final ask = TestLibrary().library.file;
      final files = over(store, ask);
      for (final item in <BundledItem>[
        _sticker,
        ...VideoStickerPack.stickers,
        ...VideoStickerPack.gifs,
      ]) {
        expect(files.playerSourcesOf(item.descriptor), isEmpty);
      }
      expect(over(memory, ask).playerSourcesOf(_clip.descriptor), isEmpty);
    });
  });

  test('every file the server lists is said to be as long as it is: what the '
      'auto-download policy weighs', () async {
    final seed = BundledAccount.seed(showcaseFiles: FrameCounterPack.items);
    for (final item in [...seed.content, ...seed.files]) {
      expect(
        item.descriptor.byteSize,
        (await rootBundle.load(item.assetPath)).lengthInBytes,
        reason: item.assetPath,
      );
    }
  });
}
