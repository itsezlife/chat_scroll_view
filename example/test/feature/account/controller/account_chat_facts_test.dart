/// What the app knows of a chat's facts and when: the device's copy first,
/// the server's answer in its place, and what a slow or a failing server
/// leaves.
///
/// **Seam:** `AccountChatFacts` over `AccountChats$Fake`.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/account_chats.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_facts_codec.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_facts.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';

const _team = ChatId('team');
const _kept = ChatFacts(rights: ChatRights(writes: false), memberCount: 7);
const _changed = ChatFacts(memberCount: 13);

enum _Act { open, told, tolds }

/// The facts of one account over a server that takes a second to answer.
final class _Rig {
  _Rig(this.time, {bool kept = false}) {
    server.requests.latency = const Duration(seconds: 1);
    if (kept) keep(const ChatFactsCodec().encode(_kept));
    facts = AccountChatFacts(
      chats: AccountChats$Fake(server),
      storage: store,
      reachable: reachable,
      now: time.getClock(DateTime.utc(2026, 12, 26)).now,
    );
    server.requests.isCut = () {
      if (!cut) asked++;
      return cut;
    };
  }

  /// Whether the server cannot be reached.
  bool cut = false;

  /// How many times a request met the server: as it came, and again as its
  /// answer went out.
  int asked = 0;

  final FakeAsync time;
  final FakeKeyValueStore store = FakeKeyValueStore();
  final ValueNotifier<bool> reachable = ValueNotifier(true);
  final ChatServer$Fake server = ChatServer$Fake(
    seed: const AccountSeed(
      self: TestAccount.me,
      chats: [
        SeedChat(
          id: _team,
          title: 'Team',
          kind: ChatDeliveryKind.group,
          memberCount: 12,
        ),
      ],
    ),
  );
  late final AccountChatFacts facts;

  void keep(String text) {
    unawaited(
      store.write(
        AccountChatFacts.namespace,
        _team,
        StoredValue(text, version: ChatFactsCodec.version),
      ),
    );
    time.flushMicrotasks();
  }

  /// Opens the chat: what it opens with, before the server could answer.
  ValueListenable<ChatFactsState> open() {
    ValueListenable<ChatFactsState>? opened;
    unawaited(facts.open(_team).then((facts) => opened = facts));
    time.flushMicrotasks();
    return opened ?? fail('the open waited for the server');
  }

  void answer() => time.elapse(const Duration(seconds: 1));
}

void _test(String name, void Function(FakeAsync time) body) =>
    test(name, () => fakeAsync(body));

void main() {
  _test('a chat opens with what the device kept while the server is slow; '
      'its answer takes the place', (time) {
    final rig = _Rig(time, kept: true);

    final state = rig.open();
    expect(state.value, const ChatFactsState.loading(_kept));
    final told = <ChatFactsState>[];
    state.addListener(() => told.add(state.value));
    rig.answer();

    expect(told, [isA<ChatFactsState$Loaded>()]);
    expect(state.value.facts.memberCount, 12);
  });

  _test('a chat never opened before opens with nothing said, and the answer '
      'is kept for the next launch', (time) {
    final rig = _Rig(time);

    final state = rig.open();
    expect(state.value, const ChatFactsState.loading(ChatFacts()));
    rig.answer();

    final next = AccountChatFacts(
      chats: AccountChats$Fake(rig.server),
      storage: rig.store,
      reachable: rig.reachable,
    );
    ValueListenable<ChatFactsState>? opened;
    unawaited(next.open(_team).then((facts) => opened = facts));
    time.flushMicrotasks();
    expect(opened?.value, ChatFactsState.loading(state.value.facts));
  });

  _test('a server not reached, or refusing, leaves what the device kept; it '
      'is asked again once it is back', (time) {
    final rig = _Rig(time, kept: true);
    rig.server.requests.isCut = () => !rig.reachable.value;
    rig.reachable.value = false;

    final state = rig.open();
    rig.answer();
    expect(state.value, const ChatFactsState.failed(_kept));

    rig.reachable.value = true;
    expect(state.value, const ChatFactsState.loading(_kept));
    rig.server.requests.refusals[ChatServerRequest.chatFacts] = 'no';
    rig.answer();
    expect(state.value, const ChatFactsState.failed(_kept));
    rig.reachable
      ..value = false
      ..value = true;
    expect(
      state.value,
      const ChatFactsState.failed(_kept),
      reason: 'refused is not asked again as the link comes back',
    );

    rig.server.requests.refusals.clear();
    rig.open();
    rig.answer();
    expect(state.value, isA<ChatFactsState$Loaded>());
  });

  // What makes the app ask again, by how old the answer it holds is.
  const minute = AccountChatFacts.defaultFreshness;
  for (final (what, age, watched, act, at) in [
    ('an open', minute ~/ 2, true, _Act.open, null),
    ('an open', minute, false, _Act.open, Duration.zero),
    ('told again, watched', minute ~/ 4, true, _Act.told, minute * 3 ~/ 4),
    ('told again, watched', minute, true, _Act.told, Duration.zero),
    ('told again, unwatched', minute ~/ 4, false, _Act.told, null),
    ('told again, unwatched', minute * 2, false, _Act.told, null),
    ('told ten times, watched', minute ~/ 4, true, _Act.tolds, minute * 3 ~/ 4),
  ]) {
    final asks = switch (at) {
      null => 'asks nothing',
      Duration.zero => 'asks at once',
      final at => 'asks once, ${at.inSeconds} s later',
    };
    _test('an answer ${age.inSeconds} s old, $what: $asks', (time) {
      final rig = _Rig(time);
      final state = rig.open();
      if (watched) state.addListener(() {});
      rig.answer();
      time.elapse(age);
      rig.asked = 0;

      switch (act) {
        case _Act.open:
          rig.open();
        case _Act.told:
          rig.facts.refresh(_team);
        case _Act.tolds:
          for (var i = 0; i < 10; i++) {
            rig.facts.refresh(_team);
          }
      }
      time.flushMicrotasks();
      expect(rig.asked, at == Duration.zero ? 1 : 0);
      if (at case final at? when at > Duration.zero) {
        time.elapse(at - const Duration(milliseconds: 1));
        expect(rig.asked, 0);
        time.elapse(const Duration(milliseconds: 1));
        expect(rig.asked, 1);
      }
      rig.asked = 0;
      time.elapse(minute * 5);
      expect(rig.asked, at == null ? 0 : 1, reason: 'the answer going out');
      expect(time.pendingTimers, isEmpty);
    });
  }

  _test('a chat told again while nobody looked is asked for when it opens, '
      'once its answer is old', (time) {
    final rig = _Rig(time);
    rig.open();
    rig.answer();
    rig.server.changeChatFacts(_team, _changed);
    rig.facts.refresh(_team);

    final state = rig.open()..addListener(() {});
    expect(state.value.facts.memberCount, 12);
    time.elapse(minute + const Duration(seconds: 1));
    expect(state.value.facts, _changed);
  });

  _test('one that waits to be asked is not, once nobody looks or the account '
      'is gone', (time) {
    final rig = _Rig(time);
    void listener() {}
    final state = rig.open()..addListener(listener);
    rig.answer();
    rig.facts.refresh(_team);
    state.removeListener(listener);
    rig.asked = 0;
    time.elapse(minute * 2);
    expect(rig.asked, 0);

    state.addListener(listener);
    rig.facts.refresh(_team);
    rig.answer();
    rig.facts
      ..refresh(_team)
      ..dispose();
    expect(time.pendingTimers, isEmpty);
  });

  _test('an open while the server is asked does not ask again; a change told '
      'meanwhile does, once the answer is a minute old', (time) {
    final rig = _Rig(time);
    final state = rig.open()..addListener(() {});
    rig
      ..open()
      ..open();
    time.elapse(const Duration(milliseconds: 500));
    rig.facts.refresh(_team);
    time.elapse(const Duration(milliseconds: 500));
    expect(state.value, isA<ChatFactsState$Loaded>());
    expect(state.value.facts.memberCount, 12);

    rig.server.changeChatFacts(_team, _changed);
    time.elapse(minute);
    rig.answer();
    expect(state.value, const ChatFactsState.loaded(_changed));
    expect(time.pendingTimers, isEmpty);
  });

  _test('what is held of a chat not open is read at once, asked for the '
      'first time it is wanted', (time) {
    final rig = _Rig(time);

    expect(rig.facts.of(_team).value.facts, const ChatFacts());
    rig.answer();
    expect(rig.facts.of(_team).value.facts.memberCount, 12);
    expect(time.pendingTimers, isEmpty);
  });

  _test('a change of a chat nobody asked for asks nothing', (time) {
    _Rig(time).facts.refresh(_team);

    expect(time.pendingTimers, isEmpty);
  });

  _test('a kept text that does not decode is none', (time) {
    final rig = _Rig(time)..keep('no facts');

    expect(rig.open().value.facts, const ChatFacts());
  });

  _test('an answer after the account is gone is dropped', (time) {
    final rig = _Rig(time);
    rig.open();
    rig.facts.dispose();

    rig.answer();
    expect(rig.store.read(AccountChatFacts.namespace, _team), completion(null));
    time.flushMicrotasks();
  });
}
