/// Who reacted, without widgets: when the menu's row, the tabs and a chip's
/// popup are offered, and how a list pages.
///
/// **Seam:** `MessageReactors` and `ReactorsController` over a
/// `FakeReactorsSource`.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';

const _chat = CachedChatId('c1');

MessageReactors _of(
  MessageReactions reactions, {
  ChatKind kind = ChatKind.group,
  FakeReactorsSource? source,
}) => MessageReactors(
  source: source ?? FakeReactorsSource({}),
  chat: _chat,
  message: 1,
  reactions: reactions,
  kind: kind,
);

MessageReactions _counts(int thumbs, [int hearts = 0, bool canSee = true]) =>
    MessageReactions([
      ReactionCount(thumb, count: thumbs),
      if (hearts > 0) ReactionCount(heart, count: hearts),
    ], canSeeList: canSee);

void main() {
  test('the menu offers who reacted in a group whose list is readable', () {
    for (final (reactions, kind, offered) in [
      (_counts(2), ChatKind.group, true),
      (_counts(2, 0, false), ChatKind.group, false),
      (MessageReactions(const [], canSeeList: true), ChatKind.group, false),
      (_counts(2), ChatKind.channel, false),
      (_counts(2), ChatKind.direct, false),
    ]) {
      expect(
        _of(reactions, kind: kind).hasMenuRow,
        offered,
        reason: '$kind $reactions',
      );
    }
  });

  test('a chip opens who chose it where that is readable: always in a direct '
      'chat, never in a channel', () {
    for (final (reactions, kind, opens) in [
      (_counts(2), ChatKind.group, true),
      (_counts(2, 0, false), ChatKind.group, false),
      (_counts(2, 0, false), ChatKind.direct, true),
      (_counts(2), ChatKind.channel, false),
    ]) {
      expect(
        _of(reactions, kind: kind).opensFrom(thumb),
        opens,
        reason: '$kind $reactions',
      );
    }
    expect(_of(_counts(2)).opensFrom(fire), isFalse);
  });

  test('tabs only past ten reactions of more than one kind', () {
    for (final (reactions, tabs) in [
      (_counts(11), false),
      (_counts(5, 5), false),
      (_counts(6, 5), true),
    ]) {
      expect(_of(reactions).hasTabs, tabs, reason: '$reactions');
    }
  });

  test('a list the recent reactors cover asks nothing', () async {
    final source = FakeReactorsSource({});
    final reactors = _of(
      MessageReactions(
        const [ReactionCount(thumb, count: 2), ReactionCount(heart, count: 1)],
        recent: [reactor(1, thumb), reactor(2, heart), reactor(3, thumb)],
        canSeeList: true,
      ),
      source: source,
    );
    final all = reactors.list();
    final thumbs = reactors.list(only: thumb);
    addTearDown(all.dispose);
    addTearDown(thumbs.dispose);
    await all.load();
    await thumbs.load();
    expect(all.state.data.reactors.map((r) => r.user.value), [3, 2, 1]);
    expect(thumbs.state.data.reactors.map((r) => r.user.value), [3, 1]);
    expect(all.state.data.hasMore, isFalse);
    expect(source.requests, isEmpty);
  });

  test('a longer list pages to its end, one request at a time', () async {
    final source = FakeReactorsSource({
      (_chat, 1): [for (var i = 0; i < 120; i++) reactor(i, thumb)],
    });
    final list = _of(_counts(120), source: source).list();
    addTearDown(list.dispose);
    expect(list.state.data.expected, 120);
    source.pause();
    final first = list.load();
    list
      ..load().ignore()
      ..load().ignore();
    await pumpEventQueue();
    expect(source.requests, hasLength(1));
    expect(list.state, isA<ReactorsState$Processing>());
    source.resume();
    await first;
    expect(list.state.data.reactors, hasLength(100));
    expect(list.state.data.hasMore, isTrue);
    await list.load();
    expect(list.state.data.reactors, hasLength(120));
    expect(list.state.data.hasMore, isFalse);
    await list.load();
    expect(source.requests.map((r) => (r.limit, r.cursor)), [
      (100, null),
      (100, '100'),
    ]);
  });

  test("a reaction's own list asks for it alone, fifty at a time", () async {
    final source = FakeReactorsSource({
      (_chat, 1): [
        for (var i = 0; i < 8; i++) reactor(i, i.isEven ? thumb : heart),
      ],
    });
    final list = _of(_counts(4, 4), source: source).list(only: heart);
    addTearDown(list.dispose);
    expect(list.state.data.expected, 4);
    await list.load();
    expect(list.state.data.reactors.map((r) => r.reaction).toSet(), {heart});
    expect(source.requests.single, (
      chat: _chat,
      message: 1,
      only: heart,
      cursor: null,
      limit: 50,
    ));
  });

  test('a page that fails keeps what was read, and the next ask goes on from '
      'there', () async {
    final source = FakeReactorsSource({
      (_chat, 1): [for (var i = 0; i < 120; i++) reactor(i, thumb)],
    });
    final list = _of(_counts(120), source: source).list();
    addTearDown(list.dispose);
    await list.load();
    source.unreachable = true;
    await list.load();
    expect(list.state, isA<ReactorsState$Failed>());
    expect(list.state.data.reactors, hasLength(100));
    source.unreachable = false;
    await list.load();
    expect(list.state, isA<ReactorsState$Idle>());
    expect(list.state.data.reactors, hasLength(120));
  });

  test(
    'a list disposed while its page is on the way takes no answer',
    () async {
      final source = FakeReactorsSource({
        (_chat, 1): [reactor(1, thumb)],
      });
      final list = _of(_counts(1), source: source).list();
      source.pause();
      final load = list.load();
      await pumpEventQueue();
      list.dispose();
      source.resume();
      await load;
      expect(list.state.data.reactors, isEmpty);
    },
  );
}
