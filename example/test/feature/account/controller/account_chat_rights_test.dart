/// What the user may do in a chat: one value, whichever way the server tells
/// it.
///
/// | The list has the chat | Its summary carries | Its facts carry | The rights |
/// | --- | --- | --- | --- |
/// | yes | rights | anything | the summary's |
/// | yes | none, or text that is none | rights | the facts' |
/// | yes | none | none | nothing is denied |
/// | never did | | rights | the facts' |
/// | no longer | | anything | removed |
///
/// **Seam:** `AccountChatRights` over a chat list's value and
/// `AccountChatFacts` of a server that is asked.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_rights_codec.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_facts.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listen/listen.dart' as listen;

const _team = ChatId('team');
const _silent = ChatRights(writes: false);
const _small = ChatRights(fileSize: 5);

/// Answers every chat with [facts], and counts how often it is asked.
final class _Chats implements AccountChats {
  ChatFacts answer = const ChatFacts();
  Exception? failure;
  int asked = 0;

  @override
  Future<ChatFacts> facts(ChatId chat) async {
    asked++;
    if (failure case final failure?) throw failure;
    return answer;
  }
}

/// Never answers.
final class _Silent implements AccountChats {
  @override
  Future<ChatFacts> facts(ChatId chat) => Completer<ChatFacts>().future;
}

void main() {
  late _Chats server;
  late FakeKeyValueStore storage;
  late listen.ValueNotifier<List<ChatSummary>> chats;
  late AccountChatFacts facts;
  late AccountChatRights rights;

  ChatSummary summary({ChatRights? rights, EncodedChatRights? text}) =>
      ChatSummary(
        chat: _team,
        title: 'Team',
        kind: ChatKind.group,
        rights:
            text ??
            switch (rights) {
              final rights? => ChatRightsCodec.textOf(rights),
              null => null,
            },
      );

  setUp(() {
    server = _Chats();
    chats = listen.ValueNotifier(const []);
    storage = FakeKeyValueStore();
    facts = AccountChatFacts(
      chats: server,
      storage: storage,
      connection: ConnectionMonitor(network: true),
    );
    rights = AccountChatRights(facts: facts, chats: chats);
    addTearDown(() {
      rights.dispose();
      facts.dispose();
      chats.dispose();
    });
  });

  // The chat's facts, answered.
  Future<void> ask(ChatFacts answer) async {
    server.answer = answer;
    facts.of(_team);
    await pumpEventQueue();
  }

  test("the summary's go before the facts', and are read with no "
      'request', () async {
    chats.value = [summary(rights: _silent)];
    expect(rights.now(_team), _silent);
    expect(server.asked, 0);

    await ask(const ChatFacts(rights: _small));
    expect(rights.now(_team), _silent);
  });

  test("a summary that carries none, or none that decode, leaves the facts'; "
      'with neither, nothing is denied', () async {
    for (final row in [
      summary(),
      summary(text: const EncodedChatRights('no rights')),
    ]) {
      chats.value = [row];
      expect(rights.now(_team), const ChatRights());
    }

    await ask(const ChatFacts(rights: _small));
    expect(rights.now(_team), _small);
    chats.value = [summary()];
    expect(rights.now(_team), _small);
  });

  test("a chat the list never had has its facts'", () async {
    await ask(const ChatFacts(rights: _small));

    expect(rights.now(_team), _small);
  });

  test('a chat gone from the list is one the user was removed from, until it '
      'is back', () async {
    chats.value = [summary(rights: _silent)];
    await ask(const ChatFacts(rights: _small));
    chats.value = const [];
    expect(rights.now(_team), const ChatRights.removed());

    chats.value = [summary(rights: _small)];
    expect(rights.now(_team), _small);
  });

  // The rights the next launch opens the chat with, the server not reached.
  Future<ChatRights?> nextLaunch() async {
    final next = AccountChatFacts(
      chats: _Chats()..failure = const ChatsUnreachable(),
      storage: storage,
      connection: ConnectionMonitor(network: false),
    );
    addTearDown(next.dispose);
    final chat = await next.open(_team);
    await pumpEventQueue();
    return chat.value.facts.rights;
  }

  test('a chat the user was removed from is one at the next launch too, with '
      'the server not reached; until it is back', () async {
    chats.value = [summary(rights: _silent)];
    chats.value = const [];
    expect(await nextLaunch(), const ChatRights.removed());

    chats.value = [summary(rights: _small)];
    expect(await nextLaunch(), isNull);
  });

  // The next launch, whose list has [listed]; its server answers as [remote].
  ({
    AccountChatFacts facts,
    AccountChatRights rights,
    listen.ValueNotifier<List<ChatSummary>> list,
  })
  launch(List<ChatSummary> listed, AccountChats remote) {
    final list = listen.ValueNotifier(listed);
    final facts = AccountChatFacts(
      chats: remote,
      storage: storage,
      connection: ConnectionMonitor(network: true),
    );
    final rights = AccountChatRights(facts: facts, chats: list);
    addTearDown(() {
      rights.dispose();
      facts.dispose();
      list.dispose();
    });
    return (facts: facts, rights: rights, list: list);
  }

  test('a chat the user was removed from is one at the next launch with the '
      'server reached too, whose facts say nothing of it', () async {
    chats.value = [summary()];
    chats.value = const [];
    await pumpEventQueue();

    // The server is asked, and tells what it tells of every chat.
    final next = launch(
      const [],
      _Chats()..answer = const ChatFacts(rights: _small, memberCount: 3),
    );
    final chat = await next.facts.open(_team);
    await pumpEventQueue();
    expect(chat.value, isA<ChatFactsState$Loaded>());
    expect(chat.value.facts.memberCount, 3);
    expect(next.rights.now(_team), const ChatRights.removed());

    // And the launch after it.
    expect(await nextLaunch(), const ChatRights.removed());
  });

  for (final (name, listed) in [
    ('its list has it from the start', true),
    ('its list has it later', false),
  ]) {
    test('a chat the user is back in at the next launch is written in before '
        'the server answers for it: $name', () async {
      chats.value = [summary()];
      chats.value = const [];
      await pumpEventQueue();

      final next = launch([if (listed) summary()], _Silent());
      await next.facts.open(_team);
      if (!listed) {
        expect(next.rights.now(_team), const ChatRights.removed());
        next.list.value = [summary()];
      }

      expect(next.rights.now(_team), const ChatRights());
      await pumpEventQueue();
      expect(await nextLaunch(), isNull);
    });
  }

  test('an answer asked for before the user was removed is not kept', () async {
    chats.value = [summary(rights: _silent)];
    server.answer = const ChatFacts(rights: _small);
    facts.of(_team);
    chats.value = const [];
    await pumpEventQueue();
    expect(await nextLaunch(), const ChatRights.removed());
  });

  test('a direct chat the user deleted is not one they were removed from at '
      'the next launch', () async {
    chats.value = [
      ChatSummary(chat: _team, title: 'Ada', kind: ChatKind.direct),
    ];
    chats.value = const [];
    expect(await nextLaunch(), isNull);
  });

  test('each change is told once to who listens, whichever way it came; '
      'nothing is heard after', () async {
    final said = rights.of(_team);
    final told = <ChatRights>[];
    void listener() => told.add(said.value);
    said.addListener(listener);
    await ask(const ChatFacts(rights: _small));

    chats.value = [summary(rights: _small)];
    chats.value = [summary(rights: _silent)];
    chats.value = [summary(rights: _silent), summary(rights: _silent)];
    chats.value = const [];
    expect(told, [_small, _silent, const ChatRights.removed()]);

    said.removeListener(listener);
    chats.value = [summary(rights: _small)];
    expect(told, hasLength(3));
    expect(said.value, _small);
  });

  test('a server that fails to say the facts takes no rights away', () async {
    server.failure = const ChatsUnreachable();
    chats.value = [summary(rights: _silent)];
    rights.of(_team).addListener(() {});
    await pumpEventQueue();

    expect(server.asked, 1);
    expect(rights.now(_team), _silent);
    chats.value = [summary(rights: _small)];
    expect(rights.now(_team), _small);
  });
}
