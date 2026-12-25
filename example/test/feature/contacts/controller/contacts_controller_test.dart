/// The change of a contact: what the server was asked, what the state says
/// while it is on its way and after, and a burst of taps.
///
/// **Seam:** `ContactsController` over a chat list data source and
/// `AccountCommands`.
library;

import 'package:chat_scroll_view/testing.dart';
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/feature/contacts/controller/contacts_controller.dart';
import 'package:chat_scroll_view_example/src/feature/contacts/controller/contacts_state.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/contact_commands.dart';

const _ada = CachedChatId('ada');
const _bob = CachedChatId('bob');

ChatSummary _chat(
  String id, {
  ChatKind kind = ChatKind.direct,
  bool contact = false,
}) => ChatSummary(
  chat: CachedChatId(id),
  title: id,
  kind: kind,
  contact: contact,
);

void main() {
  late FakeChatListData data;
  late ContactCommands commands;
  late ContactsController controller;

  setUp(() {
    final list = FakeChatListCommands([
      _chat('ada', contact: true),
      _chat('bob'),
      _chat('saved'),
      _chat('team', kind: ChatKind.group),
    ]);
    data = list.fakeData;
    addTearDown(data.dispose);
    commands = ContactCommands();
    controller = ContactsController(
      data: data,
      commands: commands,
      isSaved: (chat) => chat == const CachedChatId('saved'),
    );
    addTearDown(controller.dispose);
  });

  List<CachedChatId> idsOf(List<ChatSummary> chats) => [
    for (final chat in chats) chat.chat,
  ];

  ChatSummary person(CachedChatId id) => data.chatOf(id)!;

  test('lists the people of the direct chats, the saved chat left out', () {
    expect(idsOf(controller.state.data.contacts), [_ada]);
    expect(idsOf(controller.state.data.others), [_bob]);
  });

  test('a change the server takes: on its way, then done; the person moves '
      'when the list says so', () async {
    final change = controller.change(person(_bob), contact: true);
    await pumpEventQueue();
    expect(commands.asked, [(_bob, true)]);
    expect(controller.state, isA<ContactsState$Processing>());
    expect(controller.state.data.changing, {_bob});
    expect(controller.state.data.others, isEmpty);

    commands.answer(const AccountCommandOutcome.done());
    expect(await change, const AccountCommandOutcome.done());
    expect(controller.state, isA<ContactsState$Idle>());
    expect(controller.state.data.changing, isEmpty);

    data.server = [_chat('ada', contact: true), _chat('bob', contact: true)];
    expect(
      idsOf(controller.state.data.contacts),
      unorderedEquals([_ada, _bob]),
    );
  });

  for (final outcome in const [
    AccountCommandOutcome.refused(AccountCommandOutcome.notDirect),
    AccountCommandOutcome.unreachable(),
  ]) {
    test(
      'one answered $outcome fails with it, and can be asked again',
      () async {
        final change = controller.change(person(_ada), contact: false);
        commands.answer(outcome);
        expect(await change, outcome);
        expect(
          controller.state,
          isA<ContactsState$Failed>().having((s) => s.error, 'error', outcome),
        );
        expect(idsOf(controller.state.data.contacts), [_ada]);

        final again = controller.change(person(_ada), contact: false);
        commands.answer(const AccountCommandOutcome.done());
        expect(await again, const AccountCommandOutcome.done());
      },
    );
  }

  test('one that throws fails, and the person can be changed again', () async {
    final error = StateError('no server');
    final change = controller.change(person(_ada), contact: false);
    commands.fail(error);
    expect(await change, isNull);
    expect(controller.state.error, same(error));
    expect(controller.state.data.changing, isEmpty);
  });

  test(
    'a burst on one person asks once; another person goes beside it',
    () async {
      final first = controller.change(person(_ada), contact: false);
      final second = controller.change(person(_ada), contact: false);
      expect(await second, isNull);
      final other = controller.change(person(_bob), contact: true);
      expect(commands.asked, [(_ada, false), (_bob, true)]);

      commands.answer(const AccountCommandOutcome.done());
      await first;
      expect(controller.state, isA<ContactsState$Processing>());
      expect(controller.state.data.changing, {_bob});

      commands.answer(const AccountCommandOutcome.done());
      await other;
      expect(controller.state, isA<ContactsState$Idle>());
    },
  );

  test('an answer after the page has gone changes nothing', () async {
    final own = ContactsController(
      data: data,
      commands: commands,
      isSaved: (_) => false,
    );
    final change = own.change(person(_ada), contact: false);
    own.dispose();
    commands.answer(const AccountCommandOutcome.done());
    await change;
    data.server = const [];
  });
}
