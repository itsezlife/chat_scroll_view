// Regression tests for production-readiness fixes:
//  * `ChatDataSource.dispose` / `ChatScrollController.dispose` /
//    `ChatSelectionController.dispose` are idempotent.
//  * Mutating entry points on a disposed `ChatDataSource` become silent no-ops
//    (no exceptions, no listener notifications, no late timer fires).
//  * `upsertMessage` / `upsertMessages` create chunks in `valid` status so the
//    next poll does not refetch and overwrite a local message.
//  * `retryChunk` resets `failedAttempts` / `lastError` and skips when an
//    in-flight fetch already covers the chunk.

import 'package:chat_scroll_view/src/chat_scroll/chat_data_source.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_range_fetch.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_chunk.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_common.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_controller.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_selection_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import '../chat_message.dart';

IChatMessage _msg(int i) => ChatMessage$User(
  id: i,
  sender: 'User',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: 'content $i',
);

/// Records every fetchRange call; can be told to fail or succeed.
class _RecorderDataSource extends ChatDataSource {
  final List<({int from, int to})> calls = <({int from, int to})>[];
  bool shouldFail = false;

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async {
    calls.add((from: fromId, to: toId));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (shouldFail) throw StateError('boom');
    return <IChatMessage>[for (var i = fromId; i <= toId; i++) _msg(i)];
  }
}

void main() {
  group('upsertMessage chunk status', () {
    test('a freshly-created chunk is marked valid, not dirty', () {
      final ds = _RecorderDataSource();
      addTearDown(ds.dispose);

      ds.upsertMessage(_msg(0));

      final chunk = ds.chunkAt(0)!;
      expect(chunk.status.isValid, isTrue);
      expect(chunk.status.isDirty, isFalse);
    });

    test('upsertMessages on a fresh source marks every new chunk valid', () {
      final ds = _RecorderDataSource();
      addTearDown(ds.dispose);

      ds.upsertMessages([_msg(0), _msg(64), _msg(128)]);

      for (final chunk in ds.loadedChunks) {
        expect(chunk.status.isValid, isTrue, reason: 'chunk ${chunk.index}');
      }
    });

    test('upsert into an existing dirty chunk does NOT overwrite status', () {
      // Edge case: a chunk created by the fetch path (status = dirty/fetching)
      // must not be silently promoted to valid by a later upsert — the fetch
      // is still authoritative for that chunk's pagination state.
      final ds = _RecorderDataSource();
      addTearDown(ds.dispose);

      // Forge a dirty chunk that already exists.
      ds.seedChunk(
        0,
        ChatScrollChunk(index: 0)..status = ChatMessageStatus.fetching,
      );

      ds.upsertMessage(_msg(5));

      expect(ds.chunkAt(0)!.status.isFetching, isTrue);
      expect(ds.chunkAt(0)!.status.isValid, isFalse);
    });

    test(
      'insert after chunk eviction marks dirty so sibling holes can refetch',
      () {
        final ds = _RecorderDataSource();
        addTearDown(ds.dispose);

        ds.seedBoundaries(
          oldestKnownId: 0,
          newestKnownId: 10,
          reachedOldest: true,
          reachedNewest: true,
        );
        for (var i = 0; i <= 10; i++) {
          ds.upsertMessage(_msg(i));
        }
        final chunkIndex = ChatScrollChunk.chunkOf(10);
        expect(ds.chunkAt(chunkIndex)!.status.isValid, isTrue);

        // LRU eviction of the tail chunk (viewport scrolled deep into history).
        ds.evictChunk(chunkIndex);
        expect(ds.chunkAt(chunkIndex) != null, isFalse);

        // Local send recreates the chunk with only the new row.
        ds.insertMessage(_msg(11));

        final chunk = ds.chunkAt(chunkIndex)!;
        expect(chunk.status.isDirty, isTrue);
        expect(ds.getMessage(11), isNotNull);
        expect(ds.getMessage(10), isNull);
        expect(ChatRangeFetch.needsFetch(chunk), isTrue);
      },
    );

    test('requestChunks dirties sparse-valid chunks in range before fetch', () {
      final ds = _RecorderDataSource();
      addTearDown(ds.dispose);

      ds.seedBoundaries(
        oldestKnownId: 0,
        newestKnownId: 5,
        reachedOldest: true,
        reachedNewest: true,
      );
      // Simulate insert-after-eviction without going through insertMessage:
      // valid chunk with only one filled slot.
      final chunk = ChatScrollChunk(index: 0)..status = ChatMessageStatus.valid;
      chunk.messages[5] = _msg(5);
      ds.seedChunk(0, chunk);
      expect(ChatRangeFetch.needsFetch(chunk), isFalse);

      ds.requestChunks(0, 0);

      expect(ds.chunkAt(0)!.status.isDirty, isTrue);
      expect(ds.calls, isNotEmpty);
    });
  });

  group('idempotent dispose', () {
    test('ChatDataSource.dispose is idempotent', () {
      final ds = _RecorderDataSource()
        ..dispose()
        ..dispose();
      expect(ds.isDisposed, isTrue);
    });

    test('ChatScrollController.dispose is idempotent', () {
      final c = ChatScrollController()
        ..dispose()
        ..dispose();
      expect(c.isDisposed, isTrue);
    });

    test('ChatSelectionController.dispose is idempotent', () {
      final s = ChatSelectionController()
        ..dispose()
        ..dispose();
      expect(s.isDisposed, isTrue);
    });
  });

  group('post-dispose mutations are no-ops', () {
    test('upsertMessage after dispose does not throw or notify', () {
      final ds = _RecorderDataSource();
      var notifications = 0;
      ds
        ..addDataListener(() => notifications++)
        ..dispose()
        // dispose clears the listener list — re-adding after dispose is
        // tolerated (no-op) but the listener won't fire.
        ..addDataListener(() => notifications++)
        ..upsertMessage(_msg(0))
        ..upsertMessages([_msg(1), _msg(2)]);

      expect(notifications, 0);
      expect(ds.chunkCount, 0);
    });

    test('requestChunks after dispose does not call fetchRange', () {
      final ds = _RecorderDataSource()
        ..dispose()
        ..requestChunks(0, 3);
      expect(ds.calls, isEmpty);
    });

    test('retryChunk / invalidate / cancelFetch after dispose are no-ops', () {
      final ds = _RecorderDataSource()
        ..dispose()
        // All of these would crash if they tried to touch listeners or schedule
        // timers.
        ..retryChunk(0)
        ..invalidate()
        ..cancelFetch();
      expect(ds.calls, isEmpty);
    });
  });

  group('retryChunk', () {
    test('resets failedAttempts and lastError on the targeted chunk', () async {
      final ds = _RecorderDataSource()..shouldFail = true;
      addTearDown(ds.dispose);

      // Drive one failed fetch attempt so the chunk is in error with
      // a non-zero failure counter.
      ds.requestChunks(0, 0);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final chunk = ds.chunkAt(0)!;
      expect(chunk.status.isError, isTrue);
      expect(chunk.failedAttempts, 1);
      expect(chunk.lastError, isNotNull);

      // The retry-chunk path should treat the user tap as a fresh first
      // attempt — counter and lastError reset.
      ds
        ..shouldFail = false
        ..retryChunk(0);
      expect(chunk.failedAttempts, 0);
      expect(chunk.lastError, isNull);
    });

    test('no-op when an in-flight fetch already covers the chunk', () async {
      final ds = _RecorderDataSource();
      addTearDown(ds.dispose);

      ds.requestChunks(0, 4); // starts a fetch for chunks 0..4
      final callsBefore = ds.calls.length;
      ds.retryChunk(64); // chunk 1 — inside the in-flight range
      expect(
        ds.calls.length,
        callsBefore,
        reason:
            'retryChunk should not start a new fetch when the running '
            'one already covers the requested chunk',
      );
      // Let the original fetch resolve cleanly so the tearDown is quiet.
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
  });
}
