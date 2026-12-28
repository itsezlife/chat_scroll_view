/// The folders page's guards and its refusal: a burst on a preset, on
/// "Delete", and a folder past the limit.
///
/// **Seam:** `ChatFoldersPage.route` over `ChatListCommands`; the burst calls
/// the menu entry's handler twice, as a second tap of one frame would.
library;

import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view/testing.dart';
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_filter_writes.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_folders_page.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/chat_list_rig.dart';
import '../../../support/test_l10n.dart';

final _folder = ChatFilter(
  id: const ChatFilterId(2),
  title: 'Teams',
  kinds: ChatFilterKinds.groups,
);

void main() {
  late FakeChatListCommands commands;
  late ChatListFilterWrites writes;
  late AccountCommands$Answering server;

  Future<void> pumpPage(
    WidgetTester tester, {
    ChatListActionPolicy policy = const ChatListActionPolicy(),
  }) async {
    commands = FakeChatListCommands(
      const [],
      filters: ChatFilters([_folder]),
      policy: policy,
    );
    addTearDown(commands.fakeData.dispose);
    server = AccountCommands$Answering();
    writes = ChatListFilterWrites(server, commands.local);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(strings: TestL10n.chrome, child: child!),
        ),
        home: const SizedBox.expand(),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        ChatFoldersPage.route(
          data: commands.data,
          commands: commands,
          writes: writes,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // What choosing entry [id] of the menu opened by [trigger] runs.
  VoidCallback entry(WidgetTester tester, Key trigger, String id) {
    final anchor = tester.widget<ChromeMenuAnchor>(
      find.ancestor(
        of: find.byKey(trigger),
        matching: find.byType(ChromeMenuAnchor),
      ),
    );
    return anchor
        .entries()
        .whereType<ChromeMenuAction>()
        .singleWhere((entry) => entry.id == id)
        .onSelected;
  }

  testWidgets('two taps on a preset make one folder', (tester) async {
    await pumpPage(tester);
    entry(tester, ChatFoldersPage.createKey, 'preset-unread')
      ..call()
      ..call();
    await tester.pumpAndSettle();
    expect(commands.filterWrites, hasLength(1));
  });

  testWidgets('two taps on "Delete" ask once; the answer deletes', (
    tester,
  ) async {
    await pumpPage(tester);
    entry(tester, ChatFoldersPage.menuKey(_folder.id), 'delete')
      ..call()
      ..call();
    await tester.pumpAndSettle();
    expect(find.byType(ChromeAlert, skipOffstage: false), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChromeAlert));

    await tester.tap(find.text(TestL10n.chrome.chatList.folders.delete));
    await tester.pumpAndSettle();
    expect(commands.data.filters.all, isEmpty);
    expect(find.byKey(ChatFoldersPage.rowKey(_folder.id)), findsNothing);
  });

  testWidgets('a folder past the limit is a notice on the page', (
    tester,
  ) async {
    await pumpPage(tester, policy: const ChatListActionPolicy(filterLimit: 1));
    entry(tester, ChatFoldersPage.createKey, 'preset-unread')();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(commands.filterWrites, isEmpty);
    expect(
      find.descendant(
        of: find.byType(ChatFoldersPage),
        matching: find.textContaining(
          TestL10n.chrome.chatList.folders.folderLimit,
          findRichText: true,
        ),
      ),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('a folder the server did not take goes again, and the page '
      'says so', (tester) async {
    await pumpPage(tester);
    server.outcome = const AccountCommandOutcome.unreachable();
    entry(tester, ChatFoldersPage.createKey, 'preset-unread')();
    await tester.pump();
    expect(commands.data.filters.all, hasLength(2));

    await writes.write(commands.filterWrites.single);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(commands.data.filters.all, [_folder]);
    expect(
      find.descendant(
        of: find.byType(ChatFoldersPage),
        matching: find.textContaining(
          TestL10n.en.foldersNotChanged,
          findRichText: true,
        ),
      ),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });
}
