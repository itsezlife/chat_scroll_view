import 'dart:io';

import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeTrackedTransfers;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

// The user's own sent items live in their local files (the pick's copy, a
// capture, a library asset), never in the bytes cache: a save asked the
// cache for a lease, found none, downloaded twice and failed `noLease`.
void main() {
  late Directory temp;
  late FakeTrackedTransfers engine;
  late OutgoingMedia outgoing;
  late _SourceFetcher sources;
  late TrackedTransfers transfers;
  late FakeMediaSaver saver;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('local_content_save');
    engine = FakeTrackedTransfers();
    outgoing = OutgoingMedia();
    sources = _SourceFetcher();
    outgoing.route(sources);
    transfers = ChatSaveWiring.withLocal(engine, sources: [outgoing]);
    saver = FakeMediaSaver(transfers: transfers);
  });

  tearDown(() => temp.deleteSync(recursive: true));

  SaveRequest photoOf(MediaKey key) => SaveRequest(
    key,
    name: 'photo.jpg',
    mimeType: 'image/jpeg',
    kind: SaveItemKind.photo,
  );

  // Ends every download the engine was asked for at once, with nothing
  // cached, as the app's engine ends a download of a key it cannot fetch.
  Future<List<SaveResult>> saveAll(List<SaveRequest> requests) async {
    final job = saver.saveContent(requests, const SaveDestination.gallery());
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
      for (final (:key, origin: _) in engine.downloads) {
        if (engine.valueOf(key) case AssetTransfer$None()) continue;
        engine.drive(key, AssetTransfer.none);
      }
    }
    return job.results;
  }

  test('an outgoing item picked as a file saves from that file, with no '
      'download', () async {
    final file = File('${temp.path}/pick-copy.jpg')..writeAsBytesSync([1, 2]);
    final key = outgoing.mint();
    outgoing.know(key, OutgoingSource.file(file.path));

    final results = await saveAll([photoOf(key)]);

    expect(results.single, isA<SaveResult$Saved>());
    expect(engine.downloads, isEmpty);
    expect(saver.writes.single.item.path, file.path);
    expect(saver.writes.single.item.isLeased, isTrue);
  });

  test('an outgoing item picked from the library (or the camera) saves from '
      "its source's file, given back once saved", () async {
    final file = File('${temp.path}/original.jpg')..writeAsBytesSync([3]);
    final key = outgoing.mint();
    const asset = MediaKey.remote('library-asset-1');
    sources.files[asset] = file.path;
    outgoing.know(
      key,
      const OutgoingSource.key(asset),
      descriptor: MediaDescriptor(key: key, kind: MediaKind.still),
    );

    final results = await saveAll([photoOf(key)]);

    expect(results.single, isA<SaveResult$Saved>());
    expect(engine.downloads, isEmpty);
    expect(saver.writes.single.item.path, file.path);
    expect(sources.requests.single.descriptor.key, asset);
    expect(sources.requests.single.part, FetchPart.content);
    expect(sources.released, [asset]);
  });

  test("a received item still saves from the engine's file", () async {
    final file = File('${temp.path}/cached')..writeAsBytesSync([4]);
    const key = MediaKey.remote('peer-photo');
    engine.setFile(key, file.path);

    final results = await saveAll([photoOf(key)]);

    expect(results.single, isA<SaveResult$Saved>());
    expect(saver.writes.single.item.path, file.path);
    expect(sources.requests, isEmpty, reason: 'not an outgoing key');
  });

  test('an outgoing item whose file is gone fails unavailable, not '
      'pretending to save', () async {
    final key = outgoing.mint();
    outgoing.know(key, OutgoingSource.file('${temp.path}/deleted.jpg'));

    final results = await saveAll([photoOf(key)]);

    expect(
      results.single,
      const SaveResult.failed(SaveFailure.unavailable, code: 'noLease'),
    );
  });

  test('a lease of a local file lends the file itself and never deletes '
      'it on release', () async {
    final file = File('${temp.path}/pick.pdf')..writeAsBytesSync([5]);
    final key = outgoing.mint();
    outgoing.know(key, OutgoingSource.file(file.path));

    final lease = await transfers.leaseFile(key);
    await lease!.release();

    expect(lease.path, file.path);
    expect(file.existsSync(), isTrue);
  });
}

/// The route an outgoing item's source key is fetched through: answers the
/// file [files] names for a key, and records what it was asked and given
/// back.
final class _SourceFetcher implements ContentFetcher {
  final Map<MediaKey, String> files = {};
  final List<FetchRequest> requests = [];
  final List<MediaKey> released = [];

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    requests.add(request);
    final key = request.descriptor.key;
    final path = files[key];
    if (path == null) throw const FetchFailure.permanent('no such source');
    return FetchedContent.file(path, onRelease: () => released.add(key));
  }

  @override
  bool needsDownload(MediaKey key) => false;
}
