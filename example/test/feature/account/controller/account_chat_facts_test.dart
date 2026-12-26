/// What the app knows of a chat's facts and when: the device's copy first,
/// the server's answer in its place, and what a slow or a failing server
/// leaves.
///
/// **Seam:** `AccountChatFacts` over `AccountChats$Fake`.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/account_chats.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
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
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';

const _team = ChatId('team');
const _kept = ChatFacts(rights: ChatRights(writes: false), memberCount: 7);
const _changed = ChatFacts(memberCount: 13);

/// The facts of one account over a server that takes a second to answer.
final class _Rig {
  _Rig(this.time, {bool kept = false}) {
    server.requests.latency = const Duration(seconds: 1);
    if (kept) keep(const ChatFactsCodec().encode(_kept));
    facts = AccountChatFacts(
      chats: AccountChats$Fake(server),
      storage: store,
      connection: connection,
    );
  }

  final FakeAsync time;
  final FakeKeyValueStore store = FakeKeyValueStore();
  final ConnectionMonitor connection = ConnectionMonitor(network: true);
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
      connection: rig.connection,
    );
    ValueListenable<ChatFactsState>? opened;
    unawaited(next.open(_team).then((facts) => opened = facts));
    time.flushMicrotasks();
    expect(opened?.value, ChatFactsState.loading(state.value.facts));
  });

  _test('a server not reached, or refusing, leaves what the device kept; it '
      'is asked again once the connection is back', (time) {
    final rig = _Rig(time, kept: true);
    final link = rig.connection.openLink(reachable: true);
    rig.server.requests.isCut = () => !link.reachable;
    link.reachable = false;

    final state = rig.open();
    rig.answer();
    expect(state.value, const ChatFactsState.failed(_kept));

    link.reachable = true;
    expect(state.value, const ChatFactsState.loading(_kept));
    rig.server.requests.refusals[ChatServerRequest.chatFacts] = 'no';
    rig.answer();
    expect(state.value, const ChatFactsState.failed(_kept));

    rig.server.requests.refusals.clear();
    rig.open();
    rig.answer();
    expect(state.value, isA<ChatFactsState$Loaded>());
  });

  _test('an open while the server is asked does not ask again; a change told '
      'meanwhile does, once the answer is here', (time) {
    final rig = _Rig(time);
    final state = rig.open();
    rig
      ..open()
      ..open();
    time.elapse(const Duration(milliseconds: 500));
    rig.facts.refresh(_team);
    time.elapse(const Duration(milliseconds: 500));
    expect(state.value, isA<ChatFactsState$Loading>());
    expect(state.value.facts.memberCount, 12);

    rig.server.changeChatFacts(_team, _changed);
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
