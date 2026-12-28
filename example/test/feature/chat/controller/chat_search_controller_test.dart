/// The search in an open chat over its list: a query goes to its newest hit,
/// each step to the next one, once the list has come to a rest.
library;

import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_state.dart';
import 'package:chat_ui/chat_ui.dart' show ChatMessageArchive;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _Archive source;
  late ChatScrollController scroll;
  late ChatSearchController search;

  setUp(() {
    // Hits for "needle" at 20, 100 and 180; for "pin" at 60.
    source = _Archive(200, {
      20: 'a needle',
      60: 'a pin',
      100: 'Needle again',
      180: 'the last needle',
    });
    scroll = ChatScrollController();
    search = ChatSearchController(dataSource: source, scroll: scroll);
  });
  tearDown(() {
    if (!search.isDisposed) search.dispose();
    scroll.dispose();
    source.dispose();
  });

  Future<void> pumpList(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChatScrollView(
          dataSource: source,
          controller: scroll,
          messageBuilder: (context, id, message, status, runLayout) =>
              SizedBox(height: 60, child: Text('msg-$id')),
        ),
      ),
    );
    scroll.jumpTo(199);
    await tester.pumpAndSettle();
    expect(find.text('msg-199'), findsOneWidget);
  }

  Future<void> run(WidgetTester tester, String query) async {
    search.submit(query);
    await tester.pumpAndSettle();
  }

  ChatSearchState$Populated found() =>
      search.state as ChatSearchState$Populated;

  testWidgets('a query goes to its newest hit; steps go hit by hit and stop '
      'at both ends', (tester) async {
    await pumpList(tester);
    search.open();
    expect(search.state.isIdle, isTrue);

    await run(tester, ' needle ');
    expect(found().query, 'needle');
    expect(found().hits, [20, 100, 180]);
    expect(found().index, 2);
    expect(find.text('msg-180'), findsOneWidget);

    search.step(towardOlder: false);
    expect(found().index, 2, reason: 'no newer hit');

    search.step(towardOlder: true);
    expect(found().index, 1);
    await tester.pumpAndSettle();
    expect(find.text('msg-100'), findsOneWidget);

    search.step(towardOlder: true);
    await tester.pumpAndSettle();
    expect(found().index, 0);
    expect(find.text('msg-20'), findsOneWidget);

    search.step(towardOlder: true);
    expect(found().index, 0, reason: 'no older hit');
  });

  testWidgets('a burst of steps takes one while the list is on its way', (
    tester,
  ) async {
    await pumpList(tester);
    search.open();
    await run(tester, 'needle');

    for (var i = 0; i < 5; i++) {
      search.step(towardOlder: true);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(found().index, 1);
    await tester.pumpAndSettle();
    expect(find.text('msg-100'), findsOneWidget);
  });

  testWidgets('a newer query takes the place of the one still running', (
    tester,
  ) async {
    await pumpList(tester);
    search.open();
    final gate = source.gate = Completer<void>();
    search
      ..submit('needle')
      ..submit('pin');
    expect(search.state.isSearching, isTrue);

    gate.complete();
    await tester.pumpAndSettle();
    expect(found().query, 'pin');
    expect(found().hits, [60]);
    expect(find.text('msg-60'), findsOneWidget);
  });

  testWidgets('closed or disposed while a query runs, the list stays', (
    tester,
  ) async {
    await pumpList(tester);
    search.open();
    var gate = source.gate = Completer<void>();
    search
      ..submit('pin')
      ..close();
    gate.complete();
    await tester.pumpAndSettle();
    expect(search.state.isClosed, isTrue);
    expect(find.text('msg-199'), findsOneWidget);

    gate = source.gate = Completer<void>();
    search
      ..submit('pin')
      ..dispose();
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('msg-199'), findsOneWidget);
  });

  testWidgets('nothing found, a failure and an empty query each have their '
      'state, and none steps', (tester) async {
    await pumpList(tester);
    search.open();
    await run(tester, 'absent');
    expect(search.state.isEmpty, isTrue);
    search.step(towardOlder: true);
    expect(search.state.isEmpty, isTrue);

    source.error = StateError('offline');
    await run(tester, 'needle');
    expect(search.state.mapOrNull(failed: (s) => (s.query, s.error)), (
      'needle',
      source.error,
    ));

    await run(tester, '  ');
    expect(search.state.isIdle, isTrue);
  });
}

/// A chat of [count] messages held whole, those at [texts]' ids with a text
/// of their own; a scan of it can be held ([gate]) or fail ([error]).
class _Archive extends ChatDataSource implements ChatMessageArchive {
  _Archive(int count, Map<int, String> texts) {
    final at = DateTime(2026);
    for (var id = 0; id < count; id++) {
      upsertMessage(
        ChatMessage$User(
          id: id,
          sender: 'Ada',
          createdAt: at,
          updatedAt: at,
          content: texts[id] ?? 'hello',
        ),
      );
    }
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: count - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  Completer<void>? gate;
  Error? error;

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const [];

  @override
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId) async {
    await gate?.future;
    if (error case final error?) throw error;
    return [for (var id = fromId; id <= toId; id++) ?getMessage(id)];
  }
}
