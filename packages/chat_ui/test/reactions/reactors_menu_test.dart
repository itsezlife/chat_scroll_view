/// Who reacted, in the message menu: the row and its page, with tabs or
/// without.
///
/// **Seam:** `ReactorsMenuRow` and `ReactorsMenuPage` over a
/// `FakeReactorsSource`, and both as a `ChatMessageMenuItem.page` of
/// `ChatMessageMenu`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';

const _chat = CachedChatId('c1');

void main() {
  late FakeReactorsSource source;
  late List<int> opened;

  setUp(() {
    source = FakeReactorsSource({});
    opened = [];
  });

  // [thumbs] of users 1.., [hearts] of 101.., the newest first.
  MessageReactors reactors(int thumbs, int hearts) {
    source.reactors[(_chat, 1)] = [
      for (var i = 0; i < thumbs; i++) reactor(i + 1, thumb),
      for (var i = 0; i < hearts; i++) reactor(i + 101, heart),
    ];
    return MessageReactors(
      source: source,
      chat: _chat,
      message: 1,
      reactions: MessageReactions(
        [
          ReactionCount(thumb, count: thumbs),
          if (hearts > 0) ReactionCount(heart, count: hearts),
        ],
        recent: [reactor(1, thumb), reactor(2, thumb), reactor(3, thumb)],
        canSeeList: true,
      ),
      kind: ChatKind.group,
    );
  }

  Future<void> show(
    WidgetTester tester,
    MessageReactors reactors, {
    VoidCallback? onBack,
  }) async {
    final lists = ReactorsLists(reactors);
    addTearDown(lists.dispose);
    await tester.pumpWidget(
      reactionHost(
        ReactorsMenuPage(
          lists: lists,
          people: reactorPeople,
          onBack: onBack ?? () {},
          onOpenUser: (reactor) => opened.add(reactor.user.value),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool selected(WidgetTester tester, Reaction? reaction) => tester
      .widget<Semantics>(find.byKey(ReactorsMenuPage.tabKey(reaction)))
      .properties
      .selected!;

  testWidgets('the row says how many reacted, with up to three pictures, and '
      'a press opens', (tester) async {
    var presses = 0;
    await tester.pumpWidget(
      reactionHost(
        ReactorsMenuRow(
          reactors: reactors(4, 1),
          people: reactorPeople,
          onTap: () => presses++,
        ),
      ),
    );
    expect(find.text('5 reactions'), findsOneWidget);
    for (final user in [1, 2, 3]) {
      expect(
        find.byKey(ValueKey(ReactionChipPerson.member(UserId(user)))),
        findsOneWidget,
      );
    }
    expectChromeText(tester);
    await tester.tap(find.byType(ReactorsMenuRow));
    expect(presses, 1);
  });

  testWidgets('few reactions: the way back and everyone, no tabs', (
    tester,
  ) async {
    var backs = 0;
    await show(tester, reactors(4, 2), onBack: () => backs++);
    expect(find.byKey(ReactorsMenuPage.tabKey(null)), findsNothing);
    expect(find.byType(ReactorRow), findsNWidgets(6));
    // The way back, a gap and six rows.
    expect(tester.getSize(find.byType(ReactorsMenuPage)).height, 44 + 8 + 300);
    expectChromeText(tester, within: find.byType(ReactorsMenuPage));
    await tester.tap(find.text('Back'));
    expect(backs, 1);
    await tester.tap(reactorRow(2));
    await tester.tap(reactorRow(2));
    expect(opened, [2]);
  });

  testWidgets('more than ten of two kinds: a tab for each lists it alone, and '
      'the page takes its height', (tester) async {
    await show(tester, reactors(9, 2));
    expect(selected(tester, null), isTrue);
    expect(
      tester.getSize(find.byType(ReactorsMenuPage)).height,
      44 + 44 + 8 + 300,
    );
    await tester.tap(find.byKey(ReactorsMenuPage.tabKey(heart)));
    await tester.pumpAndSettle();
    expect(selected(tester, heart), isTrue);
    expect(reactorRow(101).hitTestable(), findsOneWidget);
    expect(reactorRow(1).hitTestable(), findsNothing);
    expect(
      tester.getSize(find.byType(ReactorsMenuPage)).height,
      44 + 44 + 8 + 100,
    );
    expectChromeText(tester, within: find.byType(ReactorsMenuPage));
  });

  testWidgets('a burst of presses on a tab shows it once and asks once', (
    tester,
  ) async {
    await show(tester, reactors(9, 2));
    source.requests.clear();
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(ReactorsMenuPage.tabKey(heart)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
    expect(source.requests.map((r) => r.only), [heart]);
    expect(reactorRow(101).hitTestable(), findsOneWidget);
    // A tab opened again keeps what it read.
    await tester.tap(find.byKey(ReactorsMenuPage.tabKey(null)));
    await tester.pumpAndSettle();
    expect(reactorRow(1).hitTestable(), findsOneWidget);
    expect(source.requests, hasLength(1));
  });

  testWidgets('a swipe pages the tabs', (tester) async {
    await show(tester, reactors(9, 2));
    await tester.fling(reactorRow(1), const Offset(-150, 0), 1200);
    await tester.pumpAndSettle();
    expect(selected(tester, thumb), isTrue);
  });

  testWidgets('in the message menu: the row opens the page in the card once '
      'in a burst, a swipe back returns, a person closes the menu', (
    tester,
  ) async {
    final lists = ReactorsLists(reactors(9, 2));
    addTearDown(lists.dispose);
    final results = <ChatMessageMenuResult?>[];
    await tester.pumpWidget(
      reactionHost(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(
              await ChatMessageMenu.show(
                context: context,
                messageRect: const Rect.fromLTWH(40, 100, 200, 48),
                tapGlobal: const Offset(400, 120),
                presentation: ChatMessageMenuPresentation.sheet,
                items: [
                  ChatMessageMenuItem.page(
                    row: (context, open) => ReactorsMenuRow(
                      reactors: lists.of,
                      people: reactorPeople,
                      onTap: open,
                    ),
                    page: (context, page) => ReactorsMenuPage(
                      lists: lists,
                      people: reactorPeople,
                      onBack: page.back,
                      onOpenUser: (reactor) {
                        opened.add(reactor.user.value);
                        page.close();
                      },
                    ),
                  ),
                  const ChatMessageMenuItem(
                    id: 'edit',
                    label: 'Edit',
                    icon: Icons.edit,
                  ),
                ],
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final row = tester.getCenter(find.byType(ReactorsMenuRow));
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(row);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
    expect(find.byType(ReactorsMenuPage), findsOneWidget);
    expect(opened, isEmpty);

    await tester.fling(reactorRow(1), const Offset(150, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.byType(ReactorsMenuPage), findsNothing);

    await tester.tap(find.byType(ReactorsMenuRow));
    await tester.pumpAndSettle();
    await tester.tap(reactorRow(2));
    await tester.pumpAndSettle();
    expect(opened, [2]);
    expect(results, [null]);
    expect(tester.takeException(), isNull);
  });
}
