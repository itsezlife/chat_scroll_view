// A jump through many chunks evicts the tail chunk; on the way back the tail
// must load real rows, never a run of placeholders that no fetch fills, and
// a scroll to the newest must end at the tail.

import 'dart:async';

import 'package:chat_scroll_view/src/chat_scroll/chat_data_source.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_navigation_diagnostics.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_chunk.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_common.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_controller.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_view.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_scrollbar.dart';
import 'package:content_model/content_model.dart' show ChatEventLevel;
import 'package:content_model/testing.dart' show RecordingDiagnostics;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chat_message.dart';

IChatMessage _msg(int i, {String sender = 'Peer'}) => ChatMessage$User(
  id: i,
  sender: sender,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: 'content $i',
);

/// A history of `0..served-1` from the source; past it, the rows the host
/// writes through the engine (sent messages). With [servesWritten] the
/// source keeps them and serves them back, as a server does; without it,
/// it serves only what the engine still holds, so a row is lost once its
/// chunk is evicted.
class _HistorySource extends ChatDataSource {
  _HistorySource(this.served, {this.servesWritten = false}) {
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: served - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  final int served;
  final bool servesWritten;
  final Map<int, IChatMessage> _written = {};
  int fetches = 0;

  /// When set, every fetch waits on it.
  Completer<void>? gate;

  void send(int id) {
    final message = _msg(id, sender: 'Me');
    _written[id] = message;
    insertMessage(message, followSelf: false);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async {
    fetches++;
    if (gate case final gate?) await gate.future;
    final upper = newestKnownId ?? served - 1;
    return [
      for (var id = fromId < 0 ? 0 : fromId; id <= toId && id <= upper; id++)
        if (id < served)
          _msg(id)
        else if (servesWritten)
          ?_written[id]
        else
          ?getMessage(id),
    ];
  }
}

Widget _app(ChatDataSource source, ChatScrollController controller) =>
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 400,
            height: 600,
            child: ChatScrollView(
              dataSource: source,
              controller: controller,
              scrollbar: const ChatScrollbar.desktop(),
              messageBuilder: (context, id, message, status, runLayout) =>
                  SizedBox(
                    height: 60,
                    child: Text(message == null ? 'skeleton-$id' : 'msg-$id'),
                  ),
            ),
          ),
        ),
      ),
    );

Future<void> _settle(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

const _served = 64 * 40;

/// Opens at the newest, places three sent rows past the history, and runs
/// through the history far past the chunk budget, so the tail chunk goes.
Future<void> _sendThenRunAway(
  WidgetTester tester,
  _HistorySource source,
  ChatScrollController controller, {
  bool confirmBeforeLeaving = false,
}) async {
  await tester.pumpWidget(_app(source, controller));
  await _settle(tester);
  for (var id = _served; id < _served + 3; id++) {
    source.send(id);
    await tester.pump();
  }
  await _settle(tester);
  expect(find.text('msg-${_served + 2}'), findsOneWidget);
  if (confirmBeforeLeaving) {
    // A refetch of the tail (a resume) returns the rows the engine holds:
    // they are confirmed, and nothing keeps their chunk any more.
    source.invalidate();
    await _settle(tester);
  }
  for (var chunk = 38; chunk >= 0; chunk -= 2) {
    controller.jumpTo(ChatScrollChunk.firstIdOf(chunk));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 200));
  }
  await _settle(tester);
  expect(source.chunkAt(ChatScrollChunk.chunkOf(_served)), isNull);
}

/// Scrolls to the newest and reports whether the flight ended.
Future<bool> _scrollToBottom(
  WidgetTester tester,
  ChatScrollController controller,
  ChatDataSource source,
) async {
  var done = false;
  unawaited(
    controller
        .animateTo(source.newestKnownId!, highlight: false)
        .then((_) => done = true),
  );
  await _settle(tester, frames: 20);
  return done;
}

void main() {
  late RecordingDiagnostics diagnostics;

  setUp(() => diagnostics = RecordingDiagnostics.install());

  testWidgets('a source that serves its sent rows brings them back', (
    tester,
  ) async {
    final source = _HistorySource(_served, servesWritten: true);
    final controller = ChatScrollController()..jumpTo(_served - 1);
    addTearDown(controller.dispose);
    addTearDown(source.dispose);

    await _sendThenRunAway(tester, source, controller);

    expect(await _scrollToBottom(tester, controller, source), isTrue);
    expect(find.textContaining('skeleton-'), findsNothing);
    expect(find.text('msg-${_served + 2}'), findsOneWidget);
    expect(controller.isAtTail.value, isTrue);
    expect(diagnostics.whereOp(ChatNavigationOp.rowsUnserved), isEmpty);
  });

  testWidgets(
    'rows the source no longer serves are not left as placeholders, and the '
    'scroll to the bottom ends at the tail',
    (tester) async {
      final source = _HistorySource(_served);
      final controller = ChatScrollController()..jumpTo(_served - 1);
      addTearDown(controller.dispose);
      addTearDown(source.dispose);

      await _sendThenRunAway(tester, source, controller);

      expect(
        await _scrollToBottom(tester, controller, source),
        isTrue,
        reason: 'the scroll to the bottom never ended',
      );
      expect(find.textContaining('skeleton-'), findsNothing);
      expect(find.text('msg-${_served - 1}'), findsOneWidget);
      expect(controller.isAtTail.value, isTrue);

      // No refetch loop over the rows the source does not serve.
      final fetches = source.fetches;
      await _settle(tester);
      expect(source.fetches, fetches);

      final unserved = diagnostics.whereOp(ChatNavigationOp.rowsUnserved);
      expect(unserved.single.level, ChatEventLevel.warning);
      expect(unserved.single.fields, containsPair('unconfirmedMissing', 3));
      expect(unserved.single.correlation.scrollId, '$_served');
    },
  );

  testWidgets(
    'rows confirmed by a refetch and then evicted are reported when the '
    'source no longer serves them',
    (tester) async {
      final source = _HistorySource(_served);
      final controller = ChatScrollController()..jumpTo(_served - 1);
      addTearDown(controller.dispose);
      addTearDown(source.dispose);

      await _sendThenRunAway(
        tester,
        source,
        controller,
        confirmBeforeLeaving: true,
      );

      expect(await _scrollToBottom(tester, controller, source), isTrue);
      expect(find.textContaining('skeleton-'), findsNothing);
      expect(controller.isAtTail.value, isTrue);
      final unserved = diagnostics.whereOp(ChatNavigationOp.rowsUnserved);
      expect(unserved, hasLength(1));
      expect(unserved.single.level, ChatEventLevel.warning);
      expect(unserved.single.fields, containsPair('heldBeforeEviction', 3));
      expect(unserved.single.fields, containsPair('returned', 0));
    },
  );

  testWidgets(
    'the provisional tail and a held row keep their chunk through the run',
    (tester) async {
      final source = _HistorySource(_served);
      final identities = Expando<String>();
      source.identityOf = (message) => identities[message];
      final controller = ChatScrollController()..jumpTo(_served - 1);
      addTearDown(controller.dispose);
      addTearDown(source.dispose);
      await tester.pumpWidget(_app(source, controller));
      await _settle(tester);

      // A failed send held where it is, then one still sending (64 rows on,
      // in a chunk of its own).
      final failed = _msg(_served, sender: 'Me');
      identities[failed] = 'failed';
      source.insertMessage(failed, followSelf: false);
      await tester.pump();
      source.holdRow(_served);
      for (var id = _served + 1; id < _served + 64; id++) {
        source.send(id);
      }
      final sending = _msg(_served + 64, sender: 'Me');
      identities[sending] = 'sending';
      source.insertMessage(sending, followSelf: false);
      await _settle(tester);

      for (var chunk = 38; chunk >= 0; chunk -= 2) {
        controller.jumpTo(ChatScrollChunk.firstIdOf(chunk));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await _settle(tester);
      expect(source.getMessage(_served), same(failed));
      expect(source.getMessage(_served + 64), same(sending));

      expect(await _scrollToBottom(tester, controller, source), isTrue);
      expect(find.textContaining('skeleton-'), findsNothing);
      expect(find.text('msg-${_served + 64}'), findsOneWidget);
      expect(controller.isAtTail.value, isTrue);
    },
  );

  group('navigation diagnostics', () {
    testWidgets(
      'a run through the history and a scroll to the bottom are in the log',
      (tester) async {
        final source = _HistorySource(_served, servesWritten: true);
        final controller = ChatScrollController()..jumpTo(_served - 1);
        addTearDown(controller.dispose);
        addTearDown(source.dispose);

        await _sendThenRunAway(tester, source, controller);
        expect(await _scrollToBottom(tester, controller, source), isTrue);

        final requested = diagnostics.whereOp(ChatNavigationOp.chunkRequested);
        expect(requested, isNotEmpty);
        expect(requested.first.fields, contains('fromId'));
        expect(diagnostics.whereOp(ChatNavigationOp.chunkServed), isNotEmpty);
        final evicted = diagnostics.whereOp(ChatNavigationOp.chunkEvicted);
        expect(
          evicted.map((event) => event.fields['chunk']),
          contains(ChatScrollChunk.chunkOf(_served)),
        );
        final navigate = diagnostics.whereOp(
          ChatNavigationOp.navigateRequested,
        );
        expect(navigate.single.fields, containsPair('toNewest', true));
        expect(navigate.single.correlation.scrollId, '${source.newestKnownId}');
        final settled = diagnostics.whereOp(ChatNavigationOp.navigateSettled);
        expect(settled.single.level, ChatEventLevel.debug);
        expect(settled.single.fields, containsPair('atTail', true));
      },
    );

    testWidgets('placeholders that stay are reported stuck, then cleared', (
      tester,
    ) async {
      final source = _HistorySource(_served)..gate = Completer<void>();
      final controller = ChatScrollController()..jumpTo(_served - 1);
      addTearDown(controller.dispose);
      addTearDown(source.dispose);

      await tester.pumpWidget(_app(source, controller));
      await tester.pump();
      expect(find.textContaining('skeleton-'), findsWidgets);
      final shown = diagnostics.whereOp(ChatNavigationOp.placeholdersShown);
      expect(shown.single.fields, containsPair('lastId', _served - 1));
      expect(diagnostics.whereOp(ChatNavigationOp.placeholdersStuck), isEmpty);

      await tester.pump(const Duration(seconds: 4));
      final stuck = diagnostics.whereOp(ChatNavigationOp.placeholdersStuck);
      expect(stuck.single.level, ChatEventLevel.warning);
      expect(stuck.single.fields, containsPair('fetchInFlight', true));
      expect(stuck.single.fields['chunks'], contains('39:fetching'));

      source.gate!.complete();
      await _settle(tester);
      expect(find.textContaining('skeleton-'), findsNothing);
      expect(
        diagnostics.whereOp(ChatNavigationOp.placeholdersCleared).single.fields,
        contains('durationMs'),
      );
      expect(
        diagnostics.whereOp(ChatNavigationOp.placeholdersStuck),
        hasLength(1),
      );
    });

    testWidgets('a scrollbar grab logs its start and end', (tester) async {
      final source = _HistorySource(_served, servesWritten: true);
      final controller = ChatScrollController()..jumpTo(_served - 1);
      addTearDown(controller.dispose);
      addTearDown(source.dispose);
      await tester.pumpWidget(_app(source, controller));
      await _settle(tester);

      final topLeft = tester.getTopLeft(find.byType(ChatScrollView));
      final gesture = await tester.startGesture(
        topLeft + const Offset(395, 540),
        kind: PointerDeviceKind.mouse,
      );
      for (var i = 1; i <= 5; i++) {
        await gesture.moveTo(topLeft + Offset(395, 540 - i * 80.0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await _settle(tester);

      final grab = diagnostics.whereOp(ChatNavigationOp.scrollbarGrab);
      expect(grab.map((event) => event.fields['phase']), ['start', 'end']);
      expect(grab.last.fields['jumps'], greaterThan(0));
      expect(grab.last.fields, containsPair('newestId', _served - 1));
    });
  });
}
