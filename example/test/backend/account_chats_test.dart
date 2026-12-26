/// What a server tells of one chat when the app asks for it: the user's
/// rights, how many members it has, the documents its messages name.
///
/// **Seam:** `AccountChats.facts`, the contract over each backend; then what
/// the in-process one alone does.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_chats.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_chats_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_account.dart';

const _team = ChatId('team');
const _news = ChatId('news');
const _strict = ChatId('strict');
const _notes = ChatDocument(key: ContentKey.document('n'), name: 'notes.txt');

ChatServer$Fake _server({DateTime Function() now = DateTime.now}) {
  final server = ChatServer$Fake(
    seed: const AccountSeed(
      self: TestAccount.me,
      chats: [
        SeedChat(
          id: _team,
          title: 'Team',
          kind: ChatDeliveryKind.group,
          memberCount: 12,
        ),
        SeedChat(id: _news, title: 'News', kind: ChatDeliveryKind.channel),
        SeedChat(
          id: _strict,
          title: 'Strict',
          kind: ChatDeliveryKind.group,
          rights: ChatServerRights.banned,
        ),
      ],
      documents: {'notes': _notes},
    ),
    now: now,
  );
  addTearDown(server.dispose);
  return server;
}

void main() {
  for (final (name, make) in <(String, AccountChats Function())>[
    (r'AccountChats$Fake', () => AccountChats$Fake(_server())),
    (r'AccountChats$Supabase', () => const AccountChats$Supabase()),
  ]) {
    test('$name: a file is held to 2000 MB, every edit may be tried, and a '
        'channel is read while the others are written in', () async {
      final chats = make();
      for (final (chat, kind) in [
        (_team, ChatDeliveryKind.group),
        (_news, ChatDeliveryKind.channel),
        // One the server does not have.
        (const ChatId.ofBackend(99), ChatDeliveryKind.privateChat),
      ]) {
        final rights = (await chats.facts(chat)).rights!;
        final value = rights.resolve(
          DateTime.now(),
          kind: kind,
          messageLength: 100,
        );
        expect(value.limits.fileSize, 2097152000, reason: chat);
        expect(value.editing, EditingCapabilities.unrestricted, reason: chat);
        expect(
          value.writeAccess.canWrite,
          kind != ChatDeliveryKind.channel,
          reason: chat,
        );
        expect(value.sending, const SendingCapabilities(), reason: chat);
      }
    });
  }

  test('a server that counts no members and names no documents says '
      'neither', () async {
    final facts = await const AccountChats$Supabase().facts(_team);

    expect(facts.memberCount, isNull);
    expect(facts.documents, isEmpty);
  });

  test('the in-process server counts the members and names the '
      'documents', () async {
    final facts = await AccountChats$Fake(_server()).facts(_team);

    expect(facts.memberCount, 12);
    expect(facts.documents, {'notes': _notes});
  });

  test('a restriction keeps its date from one answer to the next', () async {
    var now = DateTime.utc(2026, 12, 26);
    final chats = AccountChats$Fake(_server(now: () => now));

    final first = await chats.facts(_strict);
    now = now.add(const Duration(hours: 3));

    expect(await chats.facts(_strict), first);
    expect(
      first.rights?.media[MediaKind.photo],
      DenialReason.restricted(until: DateTime.utc(2026, 12, 27)),
    );
  });

  test('a request takes as long as the server does, and says when the '
      'server was not reached or refused', () {
    fakeAsync((time) {
      final server = _server();
      final chats = AccountChats$Fake(server);
      server.requests.latency = const Duration(seconds: 2);
      ChatFacts? answered;
      chats.facts(_team).then((facts) => answered = facts);
      time.elapse(const Duration(seconds: 1));
      expect(answered, isNull);
      time.elapse(const Duration(seconds: 1));
      expect(answered?.memberCount, 12);

      Object? failure() {
        Object? error;
        chats.facts(_team).then<void>((_) {}, onError: (Object e) => error = e);
        time.elapse(const Duration(seconds: 2));
        return error;
      }

      server.requests.isCut = () => true;
      expect(failure(), isA<ChatsUnreachable>());
      server.requests.isCut = () => false;
      server.requests.refusals[ChatServerRequest.chatFacts] = 'no';
      expect(
        failure(),
        isA<ChatServerRefused>().having(
          (refusal) => refusal.code,
          'code',
          'no',
        ),
      );
      server.requests.refusals.clear();
      expect(failure(), isNull);
    });
  });

  test('a chat the user was taken out of is answered with that, by this run '
      'of the server and the next', () async {
    final store = FakeKeyValueStore();
    Future<ChatServer$Fake> launch() async {
      final server = await ChatServer$Fake.load(
        store,
        seed: const AccountSeed(
          self: TestAccount.me,
          chats: [
            SeedChat(id: _team, title: 'Team', kind: ChatDeliveryKind.group),
          ],
        ),
      );
      addTearDown(server.dispose);
      return server;
    }

    final first = await launch();
    first.removeFromChat(_team);
    await pumpEventQueue();
    for (final server in [first, await launch()]) {
      expect(server.isRemovedFrom(_team), isTrue);
      await expectLater(
        server.chatFacts(_team),
        throwsA(isA<ChatServerRefused>()),
      );
      expect(
        await AccountChats$Fake(server).facts(_team),
        const ChatFacts(rights: ChatRights.removed()),
      );
    }
  });

  test('facts the server changes are told by the log as the chat again, and '
      'answered from then on', () async {
    final server = _server();
    final log = await SyncSource$Fake.load(
      server: server,
      describe: BundledPacks.describe,
    );
    addTearDown(log.dispose);
    final told = <SyncUpdate>[];
    final stop = log.listen(
      onBatch: (batch) => told.addAll(batch.updates),
      onResubscribed: () {},
    );
    addTearDown(stop);
    const changed = ChatFacts(
      rights: ChatRights(writes: false),
      memberCount: 13,
    );

    server.changeChatFacts(_team, changed);

    expect(told, [
      isA<SyncUpdate$ChatSummary>().having(
        (update) => update.summary.chat,
        'chat',
        _team,
      ),
    ]);
    expect(await AccountChats$Fake(server).facts(_team), changed);
  });
}
