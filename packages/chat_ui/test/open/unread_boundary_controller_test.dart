// The viewport's own writes (its range, its tail flag, its events) stand in
// for a laid out list.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/open/unread_boundary_controller.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_source_support.dart';

/// A read on another client, as a source tells it.
final class _ReadElsewhere extends ChangeNotifier {
  void fire() => notifyListeners();
}

/// A chat served from the message cache first, over a server that has the
/// messages [server].
final class _CachedChat extends ChatDataSource with CachedChatHistory {
  _CachedChat(this.server) {
    seedBoundaries(
      oldestKnownId: server.first,
      newestKnownId: server.last,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  final Set<int> server;

  @override
  Future<List<IChatMessage>> fetchFromServer({
    required int fromId,
    required int toId,
  }) async => [
    for (final id in server)
      if (id >= fromId && id <= toId) TestMessage(id),
  ];
}

final class _RowCodec extends Codec<IChatMessage, CachedMessage> {
  const _RowCodec();

  @override
  Converter<IChatMessage, CachedMessage> get encoder => const _RowEncoder();

  @override
  Converter<CachedMessage, IChatMessage> get decoder => const _RowDecoder();
}

final class _RowEncoder extends Converter<IChatMessage, CachedMessage> {
  const _RowEncoder();

  @override
  CachedMessage convert(IChatMessage input) => CachedMessage(
    id: input.id,
    sender: input.sender,
    createdAt: input.createdAt,
    updatedAt: input.updatedAt,
    body: '',
  );
}

final class _RowDecoder extends Converter<CachedMessage, IChatMessage> {
  const _RowDecoder();

  @override
  IChatMessage convert(CachedMessage input) => TestMessage(input.id);
}

/// A range whose built rows run from [first] to [last].
ChatVisibleRange _range(int first, int last) => (
  firstId: first,
  lastId: last,
  paintBandHeight: 600,
  anyRowFillsBand: false,
  firstRow: (id: first, visibleFraction: 1, height: 60),
  lastRow: (id: last, visibleFraction: 1, height: 60),
  anchorNextRow: null,
);

void _hide() {
  final binding = TestWidgetsFlutterBinding.instance;
  const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ].forEach(binding.handleAppLifecycleStateChanged);
  addTearDown(() {
    if (binding.lifecycleState != AppLifecycleState.resumed) _show();
  });
}

void _show() {
  const [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ].forEach(TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('host writes', () {
    const count = 151;
    const boundaryId = 51;

    late _ReadElsewhere readElsewhere;

    ({TestChatSource ds, UnreadBoundaryController boundary, List<int?> heard})
    holder({
      int? initial = boundaryId,
      Set<int> omit = const {},
      Set<int> own = const {},
    }) {
      final ds = TestChatSource(count, omit: omit, own: own);
      final controller = ChatScrollController();
      readElsewhere = _ReadElsewhere();
      final boundary = UnreadBoundaryController(
        dataSource: ds,
        controller: controller,
        isSelfMessage: TestMessage.isOwn,
        boundary: initial,
        readElsewhere: readElsewhere,
      );
      final heard = <int?>[];
      boundary.addListener(() => heard.add(boundary.value));
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);
      addTearDown(boundary.dispose);
      addTearDown(readElsewhere.dispose);
      return (ds: ds, boundary: boundary, heard: heard);
    }

    test('set, move, and clear each notify once, and a cleared boundary '
        'can be set again', () {
      final (:ds, :boundary, :heard) = holder();

      boundary
        ..clear()
        ..setBoundary(boundaryId)
        ..setBoundary(boundaryId + 5)
        ..clear();

      expect(heard, <int?>[null, boundaryId, boundaryId + 5, null]);
      expect(boundary.value, isNull);
    });

    test('same-value writes are silent', () {
      final (:ds, :boundary, :heard) = holder();

      boundary
        ..setBoundary(boundaryId)
        ..clear()
        ..clear();

      expect(heard, <int?>[null]);
    });

    test('writes after dispose are silent and the value freezes', () {
      final (:ds, :boundary, :heard) = holder();
      boundary.dispose();

      boundary
        ..setBoundary(80)
        ..setPendingBoundary(90)
        ..clear();
      ds
        ..insertMessage(TestMessage(count, own: true))
        ..removeMessages([boundaryId]);
      readElsewhere.fire();

      expect(heard, isEmpty);
      expect(boundary.value, boundaryId);
    });

    test('a remove batch clears the boundary, even for an id that was '
        'never loaded', () {
      final (:ds, :boundary, :heard) = holder(omit: {120});

      ds.removeMessages([120]);

      expect(heard, <int?>[null]);
      expect(boundary.value, isNull);
    });

    for (final (name, gone, value, told) in <(String, int, int?, List<int?>)>[
      ('another row', 120, boundaryId, []),
      ('the boundary row', boundaryId, boundaryId + 1, [boundaryId + 1]),
    ]) {
      test('$name found missing by a background refresh leaves the boundary '
          'at the first unread message left', () async {
        final cache = FakeMessageCache();
        const chat = CachedChatId('chat');
        final ds = _CachedChat({for (var id = 0; id < count; id++) id})
          ..useMessageCache(cache, chat: chat, codec: const _RowCodec());
        final controller = ChatScrollController();
        addTearDown(controller.dispose);
        addTearDown(ds.dispose);
        // The device's copy, shown; the server deleted a row of it since.
        ds.requestChunks(0, 2);
        await pumpEventQueue();
        expect(ds.getMessage(gone), isNotNull);
        final boundary = UnreadBoundaryController(
          dataSource: ds,
          controller: controller,
          isSelfMessage: TestMessage.isOwn,
          boundary: boundaryId,
        );
        addTearDown(boundary.dispose);
        final heard = <int?>[];
        boundary.addListener(() => heard.add(boundary.value));
        ds
          ..server.remove(gone)
          ..invalidate()
          ..requestChunks(0, 2);
        await pumpEventQueue();

        expect(ds.getMessage(gone), isNull);
        expect(boundary.value, value);
        expect(heard, told);
      });
    }

    test('a delete the server tells of clears the boundary', () async {
      const chat = CachedChatId('chat');
      final ds = _CachedChat({for (var id = 0; id < count; id++) id})
        ..useMessageCache(
          FakeMessageCache(),
          chat: chat,
          codec: const _RowCodec(),
        );
      final controller = ChatScrollController();
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);
      ds.requestChunks(0, 2);
      await pumpEventQueue();
      final boundary = UnreadBoundaryController(
        dataSource: ds,
        controller: controller,
        isSelfMessage: TestMessage.isOwn,
        boundary: boundaryId,
      );
      addTearDown(boundary.dispose);

      ds.applyUpdates(SyncChatChanges(chat, deleted: const {120}));

      expect(ds.getMessage(120), isNull);
      expect(boundary.value, isNull);
    });

    test('a remove batch drops a pending boundary', () {
      final (:ds, :boundary, :heard) = holder(initial: null, omit: {70});

      boundary.setPendingBoundary(70);
      ds
        ..removeMessages([100])
        ..upsertMessage(TestMessage(70));

      expect(boundary.value, isNull);
      expect(heard, isEmpty);
    });

    test('an edit keeps the boundary', () {
      final (:ds, :boundary, :heard) = holder();

      ds
        ..updateMessage(TestMessage(boundaryId))
        ..updateMessages([TestMessage(60), TestMessage(61)]);

      expect(heard, isEmpty);
      expect(boundary.value, boundaryId);
    });

    test('a read elsewhere clears the boundary, pending or not', () {
      final (:ds, :boundary, :heard) = holder(omit: {70});

      readElsewhere.fire();
      expect(heard, <int?>[null]);

      boundary.setPendingBoundary(70);
      readElsewhere.fire();
      ds.upsertMessage(TestMessage(70));
      expect(boundary.value, isNull);
      expect(heard, <int?>[null]);
    });

    test('an incoming arrival never clears the boundary', () {
      final (:ds, :boundary, :heard) = holder();

      ds.insertMessage(TestMessage(count));

      expect(heard, isEmpty);
      expect(boundary.value, boundaryId);
    });

    test('a pending boundary resolves to the first loaded incoming message '
        'at or after its id', () {
      final (:ds, :boundary, :heard) = holder(initial: null, own: {60, 61});

      boundary.setPendingBoundary(60);

      expect(heard, <int?>[62]);
      expect(boundary.value, 62);
    });

    test('a pending boundary replaces the current one and waits for its '
        'row to load', () {
      final (:ds, :boundary, :heard) = holder(omit: {70});

      boundary
        ..setPendingBoundary(70)
        ..setPendingBoundary(70);
      expect(heard, <int?>[null]);

      ds.upsertMessage(TestMessage(70));
      expect(heard, <int?>[null, 70]);
      expect(boundary.value, 70);
    });

    test('a pending boundary with no incoming message up to the reached '
        'newest lapses; a later arrival does not resolve it', () {
      final (:ds, :boundary, :heard) = holder(
        initial: null,
        own: {count - 2, count - 1},
      );

      boundary.setPendingBoundary(count - 2);
      expect(boundary.value, isNull);
      boundary.setPendingBoundary(count + 5);
      expect(boundary.value, isNull);

      ds.insertMessage(TestMessage(count));
      expect(boundary.value, isNull);
      expect(heard, isEmpty);
    });

    test('a pending boundary whose rows load as own messages lapses', () {
      final (:ds, :boundary, :heard) = holder(initial: null, omit: {count - 1});

      boundary.setPendingBoundary(count - 1);
      ds
        ..upsertMessage(TestMessage(count - 1, own: true))
        ..insertMessage(TestMessage(count));
      expect(boundary.value, isNull);
      expect(heard, isEmpty);
    });

    test('an own arrival, a set, or a clear drops a pending boundary', () {
      final (:ds, :boundary, :heard) = holder(
        initial: null,
        omit: {70, 80, 90},
      );

      boundary.setPendingBoundary(70);
      ds
        ..insertMessage(TestMessage(count, own: true))
        ..upsertMessage(TestMessage(70));
      expect(boundary.value, isNull);

      boundary
        ..setPendingBoundary(80)
        ..setBoundary(boundaryId);
      ds.upsertMessage(TestMessage(80));
      expect(boundary.value, boundaryId);

      boundary
        ..setPendingBoundary(90)
        ..clear();
      ds.upsertMessage(TestMessage(90));
      expect(boundary.value, isNull);
      expect(heard, <int?>[boundaryId, null]);
    });

    test('unseenFromId is the pending search start, then the placed row, '
        'and null without a boundary', () {
      final (:ds, :boundary, :heard) = holder(
        initial: null,
        omit: {70},
        own: {70},
      );
      expect(boundary.unseenFromId, isNull);

      boundary.setPendingBoundary(70);
      expect(boundary.value, isNull);
      expect(boundary.unseenFromId, 70);

      ds.upsertMessage(TestMessage(70, own: true));
      expect(boundary.value, 71);
      expect(boundary.unseenFromId, 71);

      boundary.clear();
      expect(boundary.unseenFromId, isNull);
    });
  });

  group('the viewport', () {
    const count = 151;
    const boundaryId = 51;

    ({
      TestChatSource ds,
      ChatScrollController controller,
      UnreadBoundaryController boundary,
      List<int> jumps,
    })
    open({Set<int> omit = const {}}) {
      final ds = TestChatSource(count, omit: omit);
      final controller = ChatScrollController();
      final boundary = UnreadBoundaryController(
        dataSource: ds,
        controller: controller,
        isSelfMessage: TestMessage.isOwn,
        boundary: boundaryId,
      );
      final jumps = <int>[];
      controller.addJumpListener(jumps.add);
      addTearDown(controller.dispose);
      addTearDown(ds.dispose);
      addTearDown(boundary.dispose);
      return (ds: ds, controller: controller, boundary: boundary, jumps: jumps);
    }

    test('the separator is seen once its row is in range; a moved boundary '
        'starts unseen', () {
      final (:ds, :controller, :boundary, :jumps) = open();
      controller.visibleRange = _range(10, 20);
      expect(boundary.separatorSeen, isFalse);
      expect(boundary.unseenFromId, boundaryId);

      controller.visibleRange = _range(45, 55);
      expect(boundary.separatorSeen, isTrue);
      expect(boundary.unseenFromId, isNull);

      boundary.setBoundary(90);
      expect(boundary.separatorSeen, isFalse);
    });

    test(
      'a flight to the newest clears the boundary only when it stitched',
      () {
        for (final (path, kept) in [
          (AnimateToPath.close, true),
          (AnimateToPath.none, true),
          (AnimateToPath.stitch, false),
        ]) {
          final (:ds, :controller, :boundary, :jumps) = open();
          controller
            ..notifyScrollEvent(
              const ChatAnimateStart(count - 1, Duration.zero),
            )
            ..notifyScrollEvent(ChatAnimateEnd(count - 1, path: path));
          expect(boundary.value, kept ? boundaryId : null, reason: '$path');
        }
      },
    );

    test('a stitch to another message keeps the boundary', () {
      final (:ds, :controller, :boundary, :jumps) = open();
      controller
        ..notifyScrollEvent(const ChatAnimateStart(3, Duration.zero))
        ..notifyScrollEvent(
          const ChatAnimateEnd(3, path: AnimateToPath.stitch),
        );
      expect(boundary.value, boundaryId);
    });

    test('an open that lands at the tail clears it; one at its target keeps '
        'it', () {
      final (:ds, :controller, :boundary, :jumps) = open();
      controller.notifyTailOrTarget(TailOrTargetOutcome.target);
      expect(boundary.value, boundaryId);
      controller.notifyTailOrTarget(TailOrTargetOutcome.tail);
      expect(boundary.value, isNull);
    });

    test('while hidden, the first incoming arrival takes the boundary and '
        'the next ones leave it there', () {
      final (:ds, :controller, :boundary, :jumps) = open();
      _hide();
      ds.insertMessage(TestMessage(count));
      expect(boundary.value, count);
      ds
        ..insertMessage(TestMessage(count + 1))
        ..insertMessages([TestMessage(count + 2), TestMessage(count + 3)]);
      expect(boundary.value, count);
    });

    test('while hidden, an own arrival clears it and the next incoming one '
        'places it again', () {
      final (:ds, :controller, :boundary, :jumps) = open();
      _hide();
      ds
        ..insertMessage(TestMessage(count))
        ..insertMessage(TestMessage(count + 1, own: true));
      expect(boundary.value, isNull);
      ds.insertMessage(TestMessage(count + 2));
      expect(boundary.value, count + 2);
    });

    test('while hidden, an arrival over a tail that is not loaded moves '
        'nothing', () {
      final (:ds, :controller, :boundary, :jumps) = open(omit: {count - 1});
      _hide();
      ds
        ..insertMessage(TestMessage(count))
        ..seedBoundaries(newestKnownId: count + 1);
      expect(boundary.value, boundaryId);
    });

    test('on show, a reader who was at the tail goes to the boundary the '
        'span placed; one scrolled up stays', () {
      for (final atTail in [true, false]) {
        final (:ds, :controller, :boundary, :jumps) = open();
        controller.isAtTail = atTail;
        _hide();
        ds.insertMessage(TestMessage(count));
        _show();
        expect(boundary.value, count);
        expect(jumps, atTail ? [count] : isEmpty);
        boundary.dispose();
      }
    });

    test('on show, nothing placed or a placement cleared is no jump', () {
      final (:ds, :controller, :boundary, :jumps) = open();
      controller.isAtTail = true;
      _hide();
      _show();
      expect(jumps, isEmpty);

      _hide();
      ds
        ..insertMessage(TestMessage(count))
        ..insertMessage(TestMessage(count + 1, own: true));
      _show();
      expect(boundary.value, isNull);
      expect(jumps, isEmpty);
    });

    test('a reconnect gap starts after the newest id before the drop, or at '
        'a later read mark', () {
      final (:ds, :controller, :boundary, :jumps) = open();
      ds.insertMessages([
        TestMessage(count, own: true),
        for (var id = count + 1; id < count + 10; id++) TestMessage(id),
      ]);

      boundary.markReconnectGap(newestBeforeDrop: count - 1, readMark: 40);
      expect(boundary.value, count + 1, reason: 'own messages are skipped');

      boundary.markReconnectGap(
        newestBeforeDrop: count - 1,
        readMark: count + 4,
      );
      expect(boundary.value, count + 4);
    });

    test('the boundary row sits 39 below the band top, at alignment 0', () {
      expect(UnreadBoundaryController.rowAlignment, 0);
      expect(UnreadBoundaryController.rowPixelOffset, 39);
    });
  });
}
