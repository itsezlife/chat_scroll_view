/// The contacts page: the question before a removal, the outcome's notice
/// on the page after it, and two taps on the remove.
///
/// **Seam:** `ContactsPage.route` over a chat list data source and
/// `AccountCommands`.
library;

import 'dart:async';

import 'package:chat_scroll_view/testing.dart';
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/contacts/widget/contacts_page.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/contact_commands.dart';
import '../../../support/test_l10n.dart';

const _ada = CachedChatId('ada');

void main() {
  late ContactCommands commands;

  Future<void> pumpPage(WidgetTester tester) async {
    final list = FakeChatListCommands([
      ChatSummary(chat: _ada, title: 'Ada', contact: true),
    ]);
    addTearDown(list.fakeData.dispose);
    commands = ContactCommands();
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
        ContactsPage.route(data: list.data, commands: commands),
      ),
    );
    await tester.pumpAndSettle();
  }

  VoidCallback? removeTap(WidgetTester tester) => tester
      .widget<ChromeInk>(
        find.descendant(
          of: find.byKey(ContactsPage.removeKey(_ada)),
          matching: find.byType(ChromeInk),
        ),
      )
      .onTap;

  Future<void> confirm(WidgetTester tester) async {
    removeTap(tester)!();
    await tester.pumpAndSettle();
    await tester.tap(find.text(TestL10n.en.actionRemove));
    await tester.pumpAndSettle();
  }

  testWidgets('two taps on the remove ask once, and "no" changes nothing', (
    tester,
  ) async {
    await pumpPage(tester);
    expectChromeText(tester, within: find.byType(ContactsPage));
    removeTap(tester)!
      ..call()
      ..call();
    await tester.pumpAndSettle();
    expect(find.byType(ChromeAlert, skipOffstage: false), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChromeAlert));

    await tester.tap(find.text(TestL10n.chrome.chatList.actions.cancel));
    await tester.pumpAndSettle();
    expect(commands.asked, isEmpty);
  });

  for (final (outcome, words) in [
    (const AccountCommandOutcome.done(), TestL10n.en.contactsRemoved('Ada')),
    (
      const AccountCommandOutcome.refused('forbidden'),
      TestL10n.en.contactsUnreachable,
    ),
    (
      const AccountCommandOutcome.unreachable(),
      TestL10n.en.contactsUnreachable,
    ),
  ]) {
    testWidgets('a removal answered $outcome says so on the page', (
      tester,
    ) async {
      await pumpPage(tester);
      await confirm(tester);
      expect(commands.asked, [(_ada, false)]);
      expect(removeTap(tester), isNull, reason: 'its change is on its way');

      commands.answer(outcome);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.descendant(
          of: find.byType(ContactsPage),
          matching: find.textContaining(words, findRichText: true),
        ),
        findsOneWidget,
      );
      expect(removeTap(tester), isNotNull);
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });
  }
}
