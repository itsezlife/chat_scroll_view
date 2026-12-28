import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ChatHeaderController<String> header;
  late ChatHeaderRecorder<String> heard;

  setUp(() {
    header = ChatHeaderController();
    heard = ChatHeaderRecorder(header);
    addTearDown(header.dispose);
  });

  test('the mode: the selection over the search over the chat', () {
    for (final (count, search, mode) in [
      (0, false, ChatHeaderMode.chat),
      (0, true, ChatHeaderMode.search),
      (1, false, ChatHeaderMode.selection),
      (1, true, ChatHeaderMode.selection),
    ]) {
      header
        ..setSearchOpen(open: search)
        ..setSelection(count);
      expect(header.value.mode, mode, reason: 'count $count, search $search');
    }
  });

  test('a search opened before the header is in its first state', () {
    final opened = ChatHeaderController<String>(searchOpen: true);
    expect(opened.value.mode, ChatHeaderMode.search);
    opened.dispose();
  });

  group('a selection', () {
    test('follows its count and actions', () {
      header
        ..setSelection(1, actions: ['copy', 'delete'])
        ..setSelection(2, actions: ['delete']);
      expect(
        header.value.selection,
        const ChatHeaderSelectionState(count: 2, actions: ['delete'], run: 1),
      );
    });

    test('that ends keeps what it showed', () {
      header
        ..setSelection(3, actions: ['delete'])
        ..setSelection(0);
      expect(header.value.mode, ChatHeaderMode.chat);
      expect(header.value.selection.count, 3);
      expect(header.value.selection.actions, ['delete']);
    });

    test('is a new run each time it starts, not as it grows', () {
      final runs = <int>[];
      for (final count in [1, 2, 0, 1, 0, 5]) {
        header.setSelection(count);
        runs.add(header.value.selection.run);
      }
      expect(runs, [1, 1, 1, 2, 2, 3]);
    });

    test('over the search leaves it open below', () {
      header
        ..setSearchOpen(open: true)
        ..setSelection(1)
        ..setSelection(0);
      expect(heard.transitions, [
        (ChatHeaderMode.chat, ChatHeaderMode.search),
        (ChatHeaderMode.search, ChatHeaderMode.selection),
        (ChatHeaderMode.selection, ChatHeaderMode.search),
      ]);
    });
  });

  group('listeners', () {
    test('of transitions do not hear the count', () {
      header
        ..setSelection(1)
        ..setSelection(2);
      expect(heard.states, hasLength(2));
      expect(heard.transitions, hasLength(1));
    });

    test('hear a search that closes under a selection as a transition', () {
      header
        ..setSearchOpen(open: true)
        ..setSelection(1)
        ..setSearchOpen(open: false);
      expect(heard.transitions.last, (
        ChatHeaderMode.selection,
        ChatHeaderMode.selection,
      ));
    });

    test('hear nothing for what does not change', () {
      header
        ..setSearchOpen(open: false)
        ..setSelection(0, actions: ['delete'])
        ..setSelection(1, actions: ['delete'])
        ..setSelection(1, actions: ['delete']);
      expect(heard.states, hasLength(1));
    });

    test('added twice hear once; removed, nothing', () {
      var count = 0;
      void listener() => count++;
      header
        ..addListener(listener)
        ..addListener(listener)
        ..setSelection(1);
      expect(count, 1);
      header
        ..removeListener(listener)
        ..setSelection(2);
      expect(count, 1);
    });
  });

  group('back', () {
    /// Taps back five times, then once more after it is done.
    Future<int> backs({required bool leaves}) async {
      var ran = 0;
      Future<bool> onBack() async {
        ran++;
        return leaves;
      }

      for (var tap = 0; tap < 5; tap++) {
        header.back(onBack);
      }
      expect(ran, 1);
      await pumpEventQueue();
      header.back(onBack);
      await pumpEventQueue();
      return ran;
    }

    test('a burst that left the page left it once, for good', () async {
      expect(await backs(leaves: true), 1);
      expect(header.isBusy, isTrue);
    });

    test('one that did not leave lets the next through', () async {
      expect(await backs(leaves: false), 2);
    });

    test('from the search or the selection never shuts the header', () async {
      header.setSearchOpen(open: true);
      expect(await backs(leaves: true), 2);
      header.setSelection(1);
      expect(await backs(leaves: true), 2);
    });
  });

  test('a button is dropped while what another opened is up', () async {
    final menu = Completer<void>();
    var opened = 0;
    for (var tap = 0; tap < 3; tap++) {
      header.tap(() {
        opened++;
        return menu.future;
      });
    }
    header.back(() async => fail('the menu is up'));
    expect(opened, 1);
    menu.complete();
    await pumpEventQueue();
    expect(header.isBusy, isFalse);
  });

  test('after the dispose nothing changes, runs or is told', () {
    header
      ..dispose()
      ..dispose()
      ..setSelection(1)
      ..setSearchOpen(open: true)
      ..back(() async => fail('disposed'))
      ..tap(() async => fail('disposed'));
    expect(header.isDisposed, isTrue);
    expect(header.value.mode, ChatHeaderMode.chat);
    expect(heard.states, isEmpty);
  });
}
