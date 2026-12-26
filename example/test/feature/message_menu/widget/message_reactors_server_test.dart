/// The message menu's list of who reacted, over a server that is slow or
/// refuses.
///
/// **Seam:** `ReactorsMenuPage` over the in-process server's
/// `ChatServerRequest.reactors`.
library;

import 'package:chat_scroll_view_example/src/backend/fake/account_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';
import '../../../support/test_reactions.dart';

const _chat = ChatId('c');
const _thumb = Reaction.emoji('👍');
final _failed = ChromeStringsPresets.english.reaction.loadFailed;

void main() {
  late ChatServer$Fake server;

  setUp(() {
    server = ChatServer$Fake(seed: TestAccount.seed)..open(_chat, nextId: 3);
    for (final user in [1, 2, 3]) {
      server.react(_chat, 1, user: UserId(user), reactions: [_thumb]);
    }
  });
  tearDown(() => server.dispose());

  Future<void> open(WidgetTester tester) async {
    final lists = ReactorsLists(
      MessageReactors(
        source: AccountReactions$Fake(server).reactors,
        chat: _chat,
        message: 1,
        reactions: MessageReactions(const [
          ReactionCount(_thumb, count: 3),
        ], canSeeList: true),
        kind: ChatKind.group,
      ),
    );
    addTearDown(lists.dispose);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.light(),
        child: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: MaterialApp(
            home: ChromeTextRoot(
              child: Center(
                child: SizedBox(
                  width: 280,
                  child: ReactorsMenuPage(
                    lists: lists,
                    people: ReactorPeople(
                      nameOf: (person) => 'Someone',
                      personBuilder: (_, _, size) =>
                          SizedBox.square(dimension: size),
                      set: TestReactions.bundled,
                    ),
                    onBack: () {},
                    onOpenUser: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('slow: rows wait in the people\'s place, then the people', (
    tester,
  ) async {
    server.requests.latencies[ChatServerRequest.reactors] = const Duration(
      seconds: 3,
    );
    await open(tester);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('waiting')), findsOneWidget);
    expect(find.text(_failed), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ReactorRow), findsNWidgets(3));
  });

  testWidgets('refused: a line says so, and a tap on it asks again', (
    tester,
  ) async {
    server.requests.refusals[ChatServerRequest.reactors] = 'not_now';
    await open(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_failed), findsOneWidget);
    expect(find.byType(ReactorRow), findsNothing);
    expect(tester.takeException(), isNull);

    server.requests.refusals.clear();
    await tester.tap(find.text(_failed));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ReactorRow), findsNWidgets(3));
  });
}
