/// The chat's media lists read from its history: which pictures come
/// before and after an entry, with exact counts once the history has read
/// the chat, kept current as messages arrive, go, and are confirmed. In a
/// long chat it answers from the entry's chunk and the ones beside it first,
/// and indexes the rest in the background, chunk by chunk, once.
///
/// **Seam:** `ScanningChatMediaHistory` over a `ChatDataSource`, once one
/// that is a `ChatMessageArchive` (held in memory) and once one that only
/// fetches ranges.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_media_support.dart';

void main() {
  late TestChatSource source;
  late ScanningChatMediaHistory history;

  // Message 0 a photo, 1 text, 2 an album of three (photo, video, photo), 3
  // a GIF, 4 a file, 5 a photo, 6 a photo of a protected message.
  void seed() {
    source = TestChatSource([
      TestMessage(0, media: [photo('0.0')]),
      TestMessage(1),
      TestMessage(2, media: [photo('2.0'), video('2.1'), photo('2.2')]),
      TestMessage(3, media: [gif('3.0')]),
      TestMessage(4, media: [file('4.0')]),
      TestMessage(5, media: [photo('5.0')]),
      TestMessage(6, media: [photo('6.0')], protected: true),
    ]);
    addTearDown(source.dispose);
    history = ScanningChatMediaHistory(
      source: source,
      entriesOf: TestMessage.entriesOf,
    );
    addTearDown(history.dispose);
  }

  List<String> idsOf(ChatMediaSlice? slice) => [
    for (final entry in slice!.entries) '${entry.id}',
  ];

  group('files', () {
    MediaItem document(String id, MediaForm form) => MediaItem(
      id: MediaItemId(id),
      kind: MediaItemKind.file,
      descriptor: ContentDescriptor(
        key: ContentKey.document('doc-$id'),
        mediaForm: form,
      ),
    );

    test('the files list holds every picture sent as a file, across the '
        'chat, a stack flattened in its order; no other file, and no '
        'photo', () async {
      source = TestChatSource([
        TestMessage(0, media: [document('0.0', MediaForm.still)]),
        TestMessage(1, media: [photo('1.0')]),
        TestMessage(
          2,
          media: [
            document('2.0', MediaForm.video),
            file('2.1'),
            document('2.2', MediaForm.still),
          ],
        ),
        TestMessage(3, media: [file('3.0')]),
        TestMessage(4, media: [document('4.0', MediaForm.animatedImage)]),
      ]);
      addTearDown(source.dispose);
      history = ScanningChatMediaHistory(
        source: source,
        entriesOf: TestMessage.entriesOf,
      );
      addTearDown(history.dispose);
      await history.whenIndexed();

      final slice = await history.around(
        2,
        const MediaItemId('2.2'),
        filter: ChatMediaFilter.files,
        before: 48,
        after: 48,
      );
      expect(idsOf(slice), ['item:0.0', 'item:2.0', 'item:2.2', 'item:4.0']);
      expect(slice!.fullCount, 4);
      final pictures = await history.around(
        1,
        const MediaItemId('1.0'),
        filter: ChatMediaFilter.pictures,
      );
      expect(idsOf(pictures), ['item:1.0']);
      expect(
        await history.around(
          2,
          const MediaItemId('2.1'),
          filter: ChatMediaFilter.files,
        ),
        isNull,
      );
    });
  });

  group('around', () {
    setUp(seed);

    test('the first entry: nothing before it, the rest after', () async {
      final slice = await history.around(
        0,
        const MediaItemId('0.0'),
        filter: ChatMediaFilter.pictures,
        before: 2,
        after: 2,
      );
      expect(idsOf(slice), ['item:0.0', 'item:2.0', 'item:2.1']);
      expect(slice!.skippedBefore, 0);
      expect(slice.skippedAfter, 3);
      expect(slice.fullCount, 6);
    });

    test('a middle entry, an album flattened in its order', () async {
      final slice = await history.around(
        2,
        const MediaItemId('2.1'),
        filter: ChatMediaFilter.pictures,
        before: 1,
        after: 1,
      );
      expect(idsOf(slice), ['item:2.0', 'item:2.1', 'item:2.2']);
      expect(slice!.skippedBefore, 1);
      expect(slice.skippedAfter, 2);
    });

    test('the last entry, a protected message included', () async {
      final slice = await history.around(
        6,
        const MediaItemId('6.0'),
        filter: ChatMediaFilter.pictures,
        before: 48,
        after: 48,
      );
      expect(idsOf(slice), [
        'item:0.0',
        'item:2.0',
        'item:2.1',
        'item:2.2',
        'item:5.0',
        'item:6.0',
      ]);
      expect(slice!.skippedBefore, 0);
      expect(slice.skippedAfter, 0);
      expect(slice.entries.last.messageProtected, isTrue);
      expect(slice.entries.last.sender, 'sender 6');
    });

    test('GIFs are a list of their own; files are in none', () async {
      final gifs = await history.around(
        3,
        const MediaItemId('3.0'),
        filter: ChatMediaFilter.animations,
      );
      expect(idsOf(gifs), ['item:3.0']);
      expect(gifs!.fullCount, 1);

      expect(
        await history.around(
          3,
          const MediaItemId('3.0'),
          filter: ChatMediaFilter.pictures,
        ),
        isNull,
      );
      expect(
        await history.around(
          4,
          const MediaItemId('4.0'),
          filter: ChatMediaFilter.pictures,
        ),
        isNull,
      );
    });
  });

  group('before and after', () {
    setUp(seed);

    test('page until both sides are exhausted', () async {
      final older = await history.before(
        5,
        const MediaItemId('5.0'),
        filter: ChatMediaFilter.pictures,
        limit: 2,
      );
      expect(idsOf(older), ['item:2.1', 'item:2.2']);
      expect(older!.skippedBefore, 2);
      expect(older.skippedAfter, 2);

      final oldest = await history.before(
        2,
        const MediaItemId('2.1'),
        filter: ChatMediaFilter.pictures,
        limit: 48,
      );
      expect(idsOf(oldest), ['item:0.0', 'item:2.0']);
      expect(oldest!.skippedBefore, 0);

      final newer = await history.after(
        2,
        const MediaItemId('2.2'),
        filter: ChatMediaFilter.pictures,
        limit: 48,
      );
      expect(idsOf(newer), ['item:5.0', 'item:6.0']);
      expect(newer!.skippedAfter, 0);

      final none = await history.after(
        6,
        const MediaItemId('6.0'),
        filter: ChatMediaFilter.pictures,
      );
      expect(none!.entries, isEmpty);
      expect(none.skippedBefore, 6);
    });
  });

  group('membership', () {
    setUp(seed);

    test('a provisional row is left out', () async {
      source.identityOf = (message) => (message as TestMessage).clientId;
      source.insertMessage(
        TestMessage(7, media: [photo('c1.0')], clientId: 'c1'),
      );
      await pumpEventQueue();

      expect(
        await history.around(
          7,
          const MediaItemId('c1.0'),
          filter: ChatMediaFilter.pictures,
        ),
        isNull,
      );
      final last = await history.around(
        6,
        const MediaItemId('6.0'),
        filter: ChatMediaFilter.pictures,
      );
      expect(last!.skippedAfter, 0);
    });

    test('a link preview\'s media is left out', () async {
      source.insertMessage(
        TestMessage(
          7,
          media: [
            MediaItem(
              id: const MediaItemId.linkPreviewOf(
                '7',
                slot: LinkPreviewMediaSlot.photo,
              ),
              descriptor: photo('x').descriptor,
              kind: MediaItemKind.photo,
            ),
          ],
        ),
      );
      await pumpEventQueue();

      final last = await history.around(
        6,
        const MediaItemId('6.0'),
        filter: ChatMediaFilter.pictures,
      );
      expect(last!.skippedAfter, 0);
    });
  });

  group('live changes', () {
    setUp(seed);

    test('an arrival raises the count and tells the listeners', () async {
      await history.around(
        0,
        const MediaItemId('0.0'),
        filter: ChatMediaFilter.pictures,
      );
      var told = 0;
      history.addListener(() => told++);

      source.insertMessage(TestMessage(7, media: [photo('7.0'), photo('7.1')]));
      await pumpEventQueue();

      expect(told, 1);
      final first = await history.around(
        0,
        const MediaItemId('0.0'),
        filter: ChatMediaFilter.pictures,
        after: 0,
      );
      expect(first!.skippedAfter, 7);
    });

    test('a removal drops its entries', () async {
      await history.around(
        0,
        const MediaItemId('0.0'),
        filter: ChatMediaFilter.pictures,
      );
      source.removeMessages([2]);
      await pumpEventQueue();

      final slice = await history.around(
        5,
        const MediaItemId('5.0'),
        filter: ChatMediaFilter.pictures,
      );
      expect(idsOf(slice), ['item:0.0', 'item:5.0', 'item:6.0']);
      expect(
        await history.around(
          2,
          const MediaItemId('2.0'),
          filter: ChatMediaFilter.pictures,
        ),
        isNull,
      );
    });

    test('a confirmed send is an arrival at the tail', () async {
      source.identityOf = (message) => (message as TestMessage).clientId;
      final sending = TestMessage(7, media: [photo('c1.0')], clientId: 'c1');
      source.insertMessage(sending);
      await history.around(
        0,
        const MediaItemId('0.0'),
        filter: ChatMediaFilter.pictures,
      );
      var told = 0;
      history.addListener(() => told++);

      source.rebaseTail(
        order: const [],
        insert: [
          TestMessage(7, media: [photo('c1.0')]),
        ],
      );
      await pumpEventQueue();

      expect(told, 1);
      final sent = await history.around(
        7,
        const MediaItemId('c1.0'),
        filter: ChatMediaFilter.pictures,
        before: 0,
        after: 0,
      );
      expect(sent!.skippedBefore, 6);
      expect(sent.skippedAfter, 0);
    });

    test('an edit that changes no media tells no one', () async {
      await history.around(
        0,
        const MediaItemId('0.0'),
        filter: ChatMediaFilter.pictures,
      );
      var told = 0;
      history.addListener(() => told++);

      source.updateMessage(TestMessage(1, text: 'edited'));
      await pumpEventQueue();

      expect(told, 0);
    });
  });

  group('a source that only fetches', () {
    test('is read in full chunks, the same lists', () async {
      final remote = FetchingChatSource([
        for (var id = 0; id < 150; id++)
          TestMessage(id, media: [if (id.isEven) photo('$id.0')]),
      ]);
      addTearDown(remote.dispose);
      final scanned = ScanningChatMediaHistory(
        source: remote,
        entriesOf: TestMessage.entriesOf,
      );
      addTearDown(scanned.dispose);

      final slice = await scanned.around(
        100,
        const MediaItemId('100.0'),
        filter: ChatMediaFilter.pictures,
        before: 2,
        after: 2,
      );
      expect(idsOf(slice), [
        'item:96.0',
        'item:98.0',
        'item:100.0',
        'item:102.0',
        'item:104.0',
      ]);
      expect(slice!.skippedBefore, 48);
      expect(slice.skippedAfter, 22);
      for (final (from, to) in remote.fetched) {
        expect(from % 64, 0, reason: 'a fetch starts a chunk');
        expect((to + 1) % 64, 0, reason: 'and ends one');
      }
    });
  });

  group('a long chat', () {
    // 2000 messages, a photo in every tenth: chunks of 64 ids, 32 of them.
    late TestChatSource long;
    late ScanningChatMediaHistory scanned;

    setUp(() {
      long = TestChatSource([
        for (var id = 0; id < 2000; id++)
          TestMessage(id, media: [if (id % 10 == 0) photo('$id.0')]),
      ]);
      addTearDown(long.dispose);
      scanned = ScanningChatMediaHistory(
        source: long,
        entriesOf: TestMessage.entriesOf,
      );
      addTearDown(scanned.dispose);
    });

    test("around answers from the entry's chunk and the two beside it, "
        'before the rest is read, with no counts yet', () async {
      final slice = await scanned.around(
        1000,
        const MediaItemId('1000.0'),
        filter: ChatMediaFilter.pictures,
      );

      // Message 1000 is in chunk 15 (960 to 1023): 14 to 16 were read; the
      // background read has only begun.
      expect(long.read.take(3), [(896, 959), (960, 1023), (1024, 1087)]);
      expect(long.read.length, lessThan(5));
      expect(idsOf(slice).first, 'item:900.0');
      expect(idsOf(slice).last, 'item:1080.0');
      expect(slice!.skippedBefore, isNull);
      expect(slice.skippedAfter, isNull);
      expect(slice.counted, isFalse);
    });

    test('the rest is indexed in the background, a chunk at a time, outward '
        'from the entry; then the listeners hear and the counts are '
        'exact', () async {
      var told = 0;
      scanned.addListener(() => told++);
      await scanned.around(
        1000,
        const MediaItemId('1000.0'),
        filter: ChatMediaFilter.pictures,
      );
      await scanned.whenIndexed();

      expect(long.read, hasLength(32), reason: 'each chunk read once');
      for (final (from, to) in long.read) {
        expect(to - from, lessThanOrEqualTo(63), reason: 'a chunk at a time');
      }
      // Outward: the next reads are beside the first three.
      expect(long.read.skip(3).take(2).toSet(), {(832, 895), (1088, 1151)});
      expect(told, greaterThan(0));

      final slice = await scanned.around(
        1000,
        const MediaItemId('1000.0'),
        filter: ChatMediaFilter.pictures,
        before: 2,
        after: 2,
      );
      expect(slice!.skippedBefore, 98);
      expect(slice.skippedAfter, 97);
      expect(slice.fullCount, 200);
    });

    test('the index is kept: another open reads nothing again', () async {
      await scanned.whenIndexed();
      final reads = long.read.length;

      final slice = await scanned.around(
        10,
        const MediaItemId('10.0'),
        filter: ChatMediaFilter.pictures,
        before: 0,
      );
      expect(long.read, hasLength(reads));
      expect(slice!.skippedBefore, 1);
    });

    test('an arrival in a chunk not read yet is counted once the index '
        'reaches it', () async {
      await scanned.around(
        1000,
        const MediaItemId('1000.0'),
        filter: ChatMediaFilter.pictures,
      );
      long.insertMessage(TestMessage(2000, media: [photo('2000.0')]));
      await pumpEventQueue();
      await scanned.whenIndexed();

      final last = await scanned.around(
        2000,
        const MediaItemId('2000.0'),
        filter: ChatMediaFilter.pictures,
        before: 0,
        after: 0,
      );
      expect(last!.skippedBefore, 200);
      expect(last.skippedAfter, 0);
    });
  });
}
