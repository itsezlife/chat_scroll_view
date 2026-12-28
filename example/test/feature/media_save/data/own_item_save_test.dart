import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeTrackedTransfers;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

// A saved copy is dated by what the gallery reads from its bytes: a photo's
// EXIF capture date, a video's creation time. The user's own item kept its
// original pick as its source, so a save of it gave the gallery the
// original's capture date and the copy sat beside the original. The message
// went out as the prepared file (a photo re-encoded, with no EXIF; a video
// converted, stamped at the encode): that file is what a save of one's own
// item gives, as it does for an item received.
void main() {
  late Directory temp;
  late FakeKeyValueStore store;
  late FakeTrackedTransfers engine;
  late OutgoingMedia outgoing;
  late SentFiles sent;
  late StreamController<List<PublishJobSnapshot>> jobs;
  late FakeMediaSaver saver;
  late RecordingDiagnostics diagnostics;

  const captured = '2019:05:01 10:00:00';

  setUp(() {
    temp = Directory.systemTemp.createTempSync('own_item_save');
    diagnostics = RecordingDiagnostics.install();
    store = FakeKeyValueStore();
    engine = FakeTrackedTransfers();
    outgoing = OutgoingMedia()..route(const _NoFetcher());
    jobs = StreamController();
    sent = SentFiles(store);
    final following = sent.follow(jobs.stream);
    addTearDown(following.cancel);
    saver = FakeMediaSaver(
      transfers: ChatSaveWiring.withLocal(engine, sources: [sent, outgoing]),
    );
  });

  tearDown(() async {
    await jobs.close();
    temp.deleteSync(recursive: true);
  });

  // The user's pick: a JPEG whose EXIF names when it was taken.
  File pickedPhoto() =>
      File('${temp.path}/IMG_0001.jpg')
        ..writeAsBytesSync(_jpegTakenAt(captured));

  // What the preparation wrote: the photo re-encoded, its EXIF gone.
  File preparedPhoto() =>
      File('${temp.path}/prepared-1.jpg')..writeAsBytesSync(_jpegTakenAt(null));

  PreparedMedia preparedAt(String path, {bool original = false}) =>
      PreparedMedia(
        kind: PreparedKind.photo,
        path: path,
        isOriginal: original,
        byteSize: File(path).lengthSync(),
        mimeType: 'image/jpeg',
      );

  PublishJobSnapshot jobOf(
    MediaKey key,
    PublishItemState state, {
    PreparedMedia? media,
  }) => PublishJobSnapshot(
    id: const PublishJobId.parse('p-1'),
    state: const PublishJobState.uploading(),
    items: [
      PublishItemSnapshot(itemId: '1', key: key, state: state, sent: media),
    ],
    createdAt: DateTime.utc(2026, 11, 30),
  );

  MediaKey ownPhoto(File picked) {
    final key = outgoing.mint();
    outgoing.know(key, OutgoingSource.file(picked.path));
    return key;
  }

  SaveRequest photoOf(MediaKey key) => SaveRequest(
    key,
    name: 'IMG_0001.jpg',
    mimeType: 'image/jpeg',
    kind: SaveItemKind.photo,
  );

  Future<List<SaveResult>> save(MediaKey key) async {
    final job = saver.saveContent([
      photoOf(key),
    ], const SaveDestination.gallery());
    return job.results;
  }

  List<Object?> readsFrom() => [
    for (final event in diagnostics.whereOp(ChatSaveOp.ownItemRead))
      event.fields['from'],
  ];

  String savedText() => latin1.decode(
    File(saver.writes.single.item.path ?? '').readAsBytesSync(),
  );

  test('an own photo picked with an EXIF capture date saves the bytes it '
      'was sent as, which carry no date', () async {
    final picked = pickedPhoto();
    final prepared = preparedPhoto();
    final key = ownPhoto(picked);
    jobs.add([
      jobOf(
        key,
        const PublishItemState.uploading(sent: 0, total: 1),
        media: preparedAt(prepared.path),
      ),
    ]);
    await pumpEventQueue();

    final results = await save(key);

    expect(results.single, isA<SaveResult$Saved>());
    expect(saver.writes.single.item.path, prepared.path);
    expect(savedText(), isNot(contains(captured)));
    expect(engine.downloads, isEmpty);
    expect(diagnostics.whereOp(ChatSaveOp.ownItemRead), [
      isChatEvent(
        level: ChatEventLevel.debug,
        category: ChatEventCategory.save,
        fields: {'from': 'sent'},
      ),
    ]);
    expect(
      diagnostics.whereOp(ChatSaveOp.ownItemRead).single.correlation.mediaKey,
      key.encoded,
    );
  });

  test('the sent file is kept past the job and a restart', () async {
    final prepared = preparedPhoto();
    final key = ownPhoto(pickedPhoto());
    jobs.add([
      jobOf(
        key,
        const PublishItemState.uploading(sent: 0, total: 1),
        media: preparedAt(prepared.path),
      ),
    ]);
    await pumpEventQueue();
    jobs.add(const []);
    await pumpEventQueue();

    final restarted = SentFiles(store);
    final lease = await ChatSaveWiring.withLocal(
      engine,
      sources: [restarted, outgoing],
    ).leaseFile(key);

    expect(lease?.path, prepared.path);
    await lease!.release();
    expect(prepared.existsSync(), isTrue, reason: 'a lease never deletes it');
  });

  test('a save while the item is still prepared waits for the prepared '
      'file', () async {
    final prepared = preparedPhoto();
    final key = ownPhoto(pickedPhoto());
    jobs.add([jobOf(key, const PublishItemState.preparing(0.3))]);
    await pumpEventQueue();

    final results = save(key);
    await pumpEventQueue();
    expect(saver.writes, isEmpty, reason: 'waits for the preparation');

    jobs.add([
      jobOf(
        key,
        const PublishItemState.uploading(sent: 0, total: 1),
        media: preparedAt(prepared.path),
      ),
    ]);
    expect((await results).single, isA<SaveResult$Saved>());
    expect(saver.writes.single.item.path, prepared.path);
    expect(readsFrom(), ['sent']);
    expect(
      diagnostics.whereOp(ChatSaveOp.ownItemRead).single.fields,
      contains('waitedMs'),
    );
  });

  test('an item sent as it is (as a file, or a picture the policy kept) '
      'saves that file, date and all, as the message went out', () async {
    final picked = pickedPhoto();
    final key = ownPhoto(picked);
    jobs.add([
      jobOf(
        key,
        const PublishItemState.uploading(sent: 0, total: 1),
        media: preparedAt(picked.path, original: true),
      ),
    ]);
    await pumpEventQueue();

    await save(key);

    expect(saver.writes.single.item.path, picked.path);
    expect(savedText(), contains(captured));
  });

  test('with no sent file the item saves from its source: a sent file that '
      'is gone, or a preparation that ended without one', () async {
    final picked = pickedPhoto();
    final gone = ownPhoto(picked);
    final reused = ownPhoto(picked);
    jobs.add([
      jobOf(
        gone,
        const PublishItemState.uploading(sent: 0, total: 1),
        media: preparedAt(preparedPhoto().path),
      ),
    ]);
    await pumpEventQueue();
    File('${temp.path}/prepared-1.jpg').deleteSync();
    jobs.add([jobOf(reused, const PublishItemState.waiting())]);
    await pumpEventQueue();

    final waiting = save(reused);
    await pumpEventQueue();
    jobs.add([jobOf(reused, const PublishItemState.uploaded())]);
    await waiting;
    await save(gone);

    expect(
      [for (final write in saver.writes) write.item.path],
      [picked.path, picked.path],
    );
  });
}

// A JPEG's head: SOI, then an EXIF APP1 naming [takenAt] as its
// DateTimeOriginal when given, then EOI. Enough for a reader that looks
// for the date the way a media scan does: by the tag's text in APP1.
Uint8List _jpegTakenAt(String? takenAt) {
  final exif = switch (takenAt) {
    final at? => [
      ...ascii.encode('Exif'),
      0,
      0,
      ...ascii.encode('MM'),
      ...ascii.encode(at),
      0,
    ],
    null => const <int>[],
  };
  return Uint8List.fromList([
    0xFF, 0xD8, // SOI
    if (exif.isNotEmpty) ...[
      0xFF, 0xE1, // APP1
      (exif.length + 2) >> 8,
      (exif.length + 2) & 0xFF,
      ...exif,
    ],
    0xFF, 0xD9, // EOI
  ]);
}

final class _NoFetcher implements ContentFetcher {
  const _NoFetcher();

  @override
  Future<FetchedContent> fetch(FetchRequest request) =>
      throw const FetchFailure.permanent('no source in this test');

  @override
  bool needsDownload(MediaKey key) => false;
}
