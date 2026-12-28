/// Whom and what a message of a chat may name, asked of a server: the
/// chat's own first, a page at a time, and nobody of another chat's.
///
/// **Seam:** `MentionDirectory`, what holds over each backend's; then the
/// in-process server's answers.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/backend/fake/mention_directory.dart';
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/mention_token.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_account.dart';

const _team = ChatId('team');
const _club = ChatId('club');
const _direct = ChatId('direct');
const _boris = UserId(20);

ChatServer$Fake _server() {
  final server = ChatServer$Fake(
    seed: const AccountSeed(
      self: TestAccount.me,
      people: [
        SeedPerson(_boris, 'Boris Orlov'),
        SeedPerson(UserId(21), 'Bella Kay'),
        SeedPerson(UserId(22), 'Bo Nine', username: 'bo'),
      ],
      chats: [
        SeedChat(
          id: _team,
          title: 'Team',
          kind: ChatDeliveryKind.group,
          actors: [_boris],
        ),
        SeedChat(
          id: _club,
          title: 'Club',
          kind: ChatDeliveryKind.group,
          actors: [UserId(21)],
        ),
        SeedChat(
          id: _direct,
          title: 'Bo',
          kind: ChatDeliveryKind.privateChat,
          actors: [UserId(22)],
        ),
      ],
      hashtags: {
        _team: ['plans', 'people'],
      },
    ),
  );
  addTearDown(server.dispose);
  return server;
}

void main() {
  for (final (name, make) in <(String, MentionDirectory Function())>[
    (r'MentionDirectory$Fake', () => MentionDirectory$Fake(_server())),
    // What the Supabase backend answers: it lists nobody.
    (r'MentionDirectory$None', MentionDirectory.none),
  ]) {
    test('$name: a prefix nobody has is an empty '
        'page, and an id nobody has is nobody', () async {
      final directory = make();
      for (final kind in MentionKind.values) {
        final page = await directory.suggestions(_team, kind, 'zzz', limit: 5);
        expect(page.items, isEmpty);
        expect(page.next, isNull);
      }
      expect(await directory.mentionable(_team, {const UserId(99)}), isEmpty);
    });
  }

  test('a token is looked for where the server lists what it names', () {
    expect(
      MentionToken.queriesOf(const MentionDirectory.none().kinds),
      isEmpty,
    );
    expect(
      [
        for (final query in MentionToken.queriesOf(
          MentionDirectory$Fake(_server()).kinds,
        ))
          query.trigger,
      ],
      ['@', '#'],
    );
  });

  group(r'MentionDirectory$Fake:', () {
    late ChatServer$Fake server;
    late MentionDirectory directory;
    setUp(() {
      server = _server();
      directory = MentionDirectory$Fake(server);
    });

    Future<List<String>> labels(
      ChatId chat,
      MentionKind kind,
      String prefix,
    ) async => [
      for (final item in (await directory.suggestions(
        chat,
        kind,
        prefix,
        limit: 10,
      )).items)
        item.label,
    ];

    test('a group\'s members come first, then the others the server '
        'knows', () async {
      expect(await labels(_team, MentionKind.user, 'b'), [
        'Boris Orlov',
        'Bella Kay',
        '@bo',
      ]);
      expect(await labels(_club, MentionKind.user, 'B'), [
        'Bella Kay',
        'Boris Orlov',
        '@bo',
      ]);
      expect(
        await directory.mentionable(_team, {
          for (final id in [20, 21, 22, 99]) UserId(id),
        }),
        {20, 21, 22},
      );
    });

    test('a direct chat offers its two and nobody else', () async {
      expect(await labels(_direct, MentionKind.user, ''), ['@bo', 'Hixie']);
      expect(
        await directory.mentionable(_direct, {
          for (final id in [1, 20, 22]) UserId(id),
        }),
        {1, 22},
      );
    });

    test('a page has as many as asked, and says where the next one '
        'starts', () async {
      final first = await directory.suggestions(
        _team,
        MentionKind.user,
        '',
        limit: 1,
      );
      expect(first.items.single.label, 'Boris Orlov');
      final second = await directory.suggestions(
        _team,
        MentionKind.user,
        '',
        limit: 1,
        after: first.next,
      );
      expect(second.items.single.label, 'Bella Kay');
      expect(second.next, isNotNull);
    });

    test('a hashtag used in the chat is offered there, the last used '
        'first', () async {
      server.open(_team, nextId: 0);
      await server.send(
        const ChatServerSend(
          chatId: _team,
          clientMessageId: 'c1',
          sender: 'Me',
          body: 'See [#people](hashtag:people) and #party, not a#b',
        ),
      );
      expect(await labels(_team, MentionKind.hashtag, 'p'), [
        '#people',
        '#party',
        '#plans',
      ]);
      expect(await labels(_club, MentionKind.hashtag, 'p'), isEmpty);
    });

    test('a slow server is waited for; one cut off and one that refuses are '
        'told apart', () {
      fakeAsync((time) {
        server.requests.latency = const Duration(seconds: 2);
        Object? outcome;
        void ask() {
          outcome = null;
          directory
              .suggestions(_team, MentionKind.user, '', limit: 1)
              .then<void>(
                (page) => outcome = page.items.length,
                onError: (Object error) => outcome = error,
              );
        }

        ask();
        time.elapse(const Duration(seconds: 1));
        expect(outcome, isNull);
        time.elapse(const Duration(seconds: 1));
        expect(outcome, 1);

        server.requests.isCut = () => true;
        ask();
        time.elapse(const Duration(seconds: 2));
        expect(outcome, isA<MentionsUnreachable>());

        server.requests.isCut = () => false;
        server.requests.refusals[ChatServerRequest.members] = 'no';
        ask();
        time.elapse(const Duration(seconds: 2));
        expect(outcome, isA<ChatServerRefused>());
      });
    });
  });
}
