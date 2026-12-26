/// The account an in-process server is made with: every part of the fake
/// backend answers from its own server's, and a message says who sent it by
/// the user's id, one stored before the ids were included.
///
/// **Seam:** `AccountSeed` given to `ChatServer$Fake`, read back through the
/// server, its stored form and the parts of `AccountBackend$Fake`.
library;

import 'package:chat_capabilities/chat_capabilities.dart' show SlowMode$Active;
import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_people.dart';
import 'package:chat_scroll_view_example/src/backend/fake/seed_rights.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

const _group = ChatId('team');
const _ada = ChatId('ada');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('two servers with different seeds', () {
    const ours = AccountSeed(
      self: SelfUser(UserId(1), 'Kim'),
      account: 'ours',
      people: [SeedPerson(UserId(20), 'Ada Byron')],
      chats: [
        SeedChat(
          id: _group,
          title: 'Ours',
          kind: ChatDeliveryKind.group,
          actors: [UserId(20)],
          memberCount: 3,
          rights: SeedRights.slowMode,
        ),
      ],
      terms: SeedTerms(slowModeInterval: Duration(seconds: 5)),
      hashtags: ['ours'],
    );
    const theirs = AccountSeed(
      self: SelfUser(UserId(2), 'Lou'),
      account: 'theirs',
      people: [SeedPerson(UserId(30), 'Bo Diddley')],
      chats: [
        SeedChat(
          id: _group,
          title: 'Theirs',
          kind: ChatDeliveryKind.channel,
          memberCount: 9,
        ),
      ],
      hashtags: ['theirs'],
    );

    test('share nothing: the user, the chats, the counts, the rights and '
        'who acts are each its own', () async {
      final (a, b) = (await _backendOf(ours), await _backendOf(theirs));

      expect((a.session.user?.name, b.session.user?.name), ('Kim', 'Lou'));
      expect((a.session.account, b.session.account), ('ours', 'theirs'));
      expect(a.chats.bundled.single.title, 'Ours');
      expect(b.chats.bundled.single.title, 'Theirs');
      expect(a.chats.memberCountOf(_group, kind: ChatDeliveryKind.group), 3);
      expect(b.chats.memberCountOf(_group, kind: ChatDeliveryKind.channel), 9);
      final now = DateTime.utc(2026);
      expect(
        a.chats
            .capabilitiesOf(
              _group,
              kind: ChatDeliveryKind.group,
              messageLength: 10,
              now: now,
            )
            .slowMode,
        isA<SlowMode$Active>().having(
          (mode) => mode.interval,
          'interval',
          const Duration(seconds: 5),
        ),
      );
      expect(a.mentions.suggestionsOf('hashtag', '').single.label, '#ours');
      expect(b.mentions.suggestionsOf('hashtag', '').single.label, '#theirs');
    });

    test(
      'a send and a post are by the ids of the server\'s own people',
      () async {
        for (final (seed, own, peer) in [
          (ours, const UserId(1), const UserId(20)),
          (theirs, const UserId(2), null),
        ]) {
          final server = ChatServer$Fake(seed: seed, peerDelay: Duration.zero)
            ..open(_group, nextId: 0);
          addTearDown(server.dispose);
          await server.send(
            const ChatServerSend(
              chatId: _group,
              clientMessageId: 'c1',
              sender: 'Any name',
              body: 'mine',
            ),
          );
          server.postPeer(_group);

          expect(
            [for (final message in server.history(_group)) message.senderId],
            [own, peer],
          );
        }
      },
    );
  });

  group('a server that starts from what a build before the ids stored', () {
    // As that build wrote it: a sender is a name, and nothing else says who.
    const stored =
        '{"ada":{"nextId":13,"messages":['
        '{"id":10,"sender":"Hixie","body":"mine","sentAt":1767225600000000},'
        '{"id":11,"sender":"Peer","body":"theirs","sentAt":1767225600000000},'
        '{"id":12,"sender":"gnprice","body":"mine too","sentAt":1767225600000000}]}}';

    test('finds the account\'s user by the name; the next write has the '
        'ids', () async {
      final store = FakeKeyValueStore();
      await store.write(
        'demo_server',
        'chats',
        const StoredValue(stored, version: 1),
      );
      Future<ChatServer$Fake> launch() async {
        final server = await ChatServer$Fake.load(
          store,
          seed: BundledAccount.seed(),
        );
        addTearDown(server.dispose);
        return server;
      }

      List<UserId?> sendersOf(ChatServer$Fake server) => [
        for (final message in server.history(_ada)) message.senderId,
      ];
      const own = UserId(1);
      final first = await launch();
      expect(sendersOf(first), [own, null, own]);

      first.postPeer(_ada);
      await pumpEventQueue();
      expect(sendersOf(await launch()), [own, null, own, BundledPeople.ada.id]);
    });

    test('and the row of the device\'s cache that has that form too', () {
      final server = ChatServer$Fake(seed: BundledAccount.seed());
      addTearDown(server.dispose);
      final remote = ChatHistoryRemote$Fake(
        server,
        ChatServerRows(OutgoingMedia()),
      );
      UserId? senderOf(String name) => switch (remote.rowOf(
        CachedMessage(
          id: 10,
          sender: name,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          body:
              '{"id":10,"sender":"$name","body":"hi","sentAt":1767225600000000}',
        ),
      )) {
        ChatMessage$User(:final senderId) => senderId,
        _ => null,
      };

      expect(senderOf('Hixie'), const UserId(1));
      expect(senderOf('gnprice'), const UserId(1));
      expect(senderOf('Peer'), isNull);
    });
  });

  test('every message the bundled chats start with says who sent it, the '
      'same user under one name', () async {
    for (final messages in BundledMessages.values) {
      final histories = BundledAccount.seed(messages: messages).histories;
      final seed = await histories.of(_ada, at: DateTime.utc(2026));
      final byName = <String, UserId>{};
      for (final from in [0, seed.count - 30]) {
        final rows = await seed.read(from, from + 29, inPlace: true);
        expect(rows, isNotEmpty, reason: messages.name);
        for (final row in rows.cast<ChatMessage$User>()) {
          final id = row.senderId;
          expect(id, isNotNull, reason: '${messages.name}: ${row.sender}');
          expect(byName.putIfAbsent(row.sender, () => id!), id);
        }
      }
    }
  });
}

Future<AccountBackend$Fake> _backendOf(AccountSeed seed) async {
  final monitor = ConnectionMonitor();
  addTearDown(monitor.dispose);
  final server = ChatServer$Fake(seed: seed);
  addTearDown(server.dispose);
  final backend = await AccountBackend$Fake.open(
    server: server,
    draftOf: (_) async => null,
    monitor: monitor,
    commandLatency: Duration.zero,
    media: OutgoingMedia(),
    describe: BundledPacks.describe,
    ids: LocalIdStore(FakeKeyValueStore()),
  );
  addTearDown(backend.dispose);
  return backend;
}
