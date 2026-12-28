import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  const chatA = CachedChatId('chat.a');
  const chatB = CachedChatId('chat.b');

  ChatSummary summary(CachedChatId chat, int minute) => ChatSummary(
    chat: chat,
    title: '$chat',
    topMessage: ChatTopMessage(
      id: minute,
      sender: 's',
      date: DateTime.utc(2026, 1, 1, 0, minute),
      preview: MessagePreview.text('p'),
      outgoing: false,
    ),
  );

  SyncUpdate read(int maxId) =>
      SyncUpdate.readInbox(chatA, maxId: maxId, stillUnread: 0);

  SyncSourceContract.run(() {
    final source = FakeSyncSource()
      ..putChat(summary(chatA, 1))
      ..putChat(summary(chatB, 2));
    var reads = 0;
    return SyncSourceHarness(
      source: source,
      change: () async => source.append([read(++reads)]),
      unknownChat: const CachedChatId('chat.none'),
      openContent: () async {
        source.append(const [
          SyncUpdate.contentOpened(chatA, [7]),
        ]);
        return (chat: chatA, message: 7);
      },
    );
  });

  group('FakeSyncSource', () {
    late FakeSyncSource source;

    setUp(() => source = FakeSyncSource());

    test('appends one cursor step per update, as one live batch', () {
      final batches = <UpdateBatch>[];
      source.listen(onBatch: batches.add, onResubscribed: () {});

      final batch = source.append([read(1), read(2)]);

      expect(batch.pts, 2);
      expect(batch.ptsCount, 2);
      expect(batches, [batch]);
      expect(source.pts, 2);
    });

    test('a batch the feed lost is still in the difference', () async {
      final start = source.current;
      final batches = <UpdateBatch>[];
      source.listen(onBatch: batches.add, onResubscribed: () {});

      source.append([read(1)], live: false);

      expect(batches, isEmpty);
      expect(
        await source.difference(start),
        Difference.complete([read(1)], source.current),
      );
    });

    test('slices a difference past its slice limit', () async {
      final start = source.current;
      source
        ..sliceLimit = 2
        ..append([read(1), read(2), read(3)]);

      final first = await source.difference(start);
      final second = await source.difference(first.state);

      expect(first, isA<Difference$Slice>());
      expect(first.state.pts, 2);
      expect(second, Difference.complete([read(3)], source.current));
    });

    test(
      'answers too long from before the horizon or past the cutoff',
      () async {
        final start = source.current;
        source.append([read(1), read(2), read(3)]);

        source.tooLongPast = 2;
        expect(await source.difference(start), isA<Difference$TooLong>());

        source
          ..tooLongPast = null
          ..purge(2);
        expect(await source.difference(start), isA<Difference$TooLong>());
        expect(
          await source.difference(SyncState(pts: 2, date: source.date)),
          Difference.complete([read(3)], source.current),
        );
      },
    );

    test('refuses a cursor ahead of the log', () async {
      await expectLater(
        source.difference(SyncState(pts: 5, date: source.date)),
        throwsStateError,
      );
    });

    test('fails while unreachable, or with its failure', () async {
      source.unreachable = true;
      await expectLater(source.state(), throwsA(isA<SyncUnreachable>()));

      final refused = Exception('refused');
      source
        ..unreachable = false
        ..failure = refused;
      await expectLater(source.chats(limit: 1), throwsA(refused));
    });

    test('delivers any batch as is, and plays a resubscribe', () {
      final batches = <UpdateBatch>[];
      var resubscribed = 0;
      source.listen(onBatch: batches.add, onResubscribed: () => resubscribed++);
      final late = UpdateBatch(
        [read(1)],
        pts: 9,
        ptsCount: 1,
        date: source.date,
      );

      source
        ..deliver(late)
        ..deliver(late)
        ..resubscribe();

      expect(batches, [late, late]);
      expect(resubscribed, 1);
    });

    test(
      'records the difference requests and holds them at its gate',
      () async {
        final start = source.current;
        source.gate.pause();
        var answered = false;

        final request = source.difference(start).then((_) => answered = true);
        await Future<void>.delayed(Duration.zero);
        expect(answered, isFalse);

        source.gate.resume();
        await request;
        expect(source.differenceRequests, [start]);
      },
    );

    test('records the count cutoff of each difference asked', () async {
      final start = source.current;
      source.append([read(1), read(2)], live: false);

      expect(
        await source.difference(start, limit: 1),
        isA<Difference$TooLong>(),
      );
      expect(
        await source.difference(start, limit: 2),
        isA<Difference$Complete>(),
      );
      expect(source.differenceLimits, [1, 2]);
    });

    test('stops a feed: no callback after, the count drops', () {
      var batches = 0;
      final stop = source.listen(
        onBatch: (_) => batches++,
        onResubscribed: () {},
      );
      expect(source.listenerCount, 1);

      stop();
      source.append([read(1)]);

      expect(batches, 0);
      expect(source.listenerCount, 0);
    });
  });
}
