/// The settings page over its groups: a group left out leaves its section
/// out, and the cache row says where its clear stands, once per burst.
///
/// **Seam:** `SettingsPage.routeOf` over `SettingsGroups`.
library;

import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/message_settings.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page_frame.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_l10n.dart';
import '../../../support/test_quick_reaction.dart';
import '../../../support/test_reactions.dart';

void main() {
  Future<void> pumpPage(
    WidgetTester tester, {
    Future<void> Function()? clearMessageCache,
  }) async {
    final storage = FakeKeyValueStore();
    final largeEmoji = await MessageSettings.largeEmoji.load(storage);
    final limit = await MessageSettings.largeEmojiDesktopLimit.load(storage);
    final corners = await MessageSettings.corners.load(storage);
    final quickReaction = await TestQuickReaction.load(storage);
    addTearDown(largeEmoji.dispose);
    addTearDown(limit.dispose);
    addTearDown(corners.dispose);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: TestL10n.chrome,
            child: ChatScrollTheme(
              data: const ChatScrollThemeData(),
              child: child!,
            ),
          ),
        ),
        home: const SizedBox.expand(),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        SettingsPage.routeOf(
          SettingsGroups(
            messages: MessageSettingsGroup(
              largeEmoji: largeEmoji,
              largeEmojiDesktopLimit: limit,
              corners: corners,
              quickReaction: quickReaction,
              availableReactions: TestReactions.bundled.available,
            ),
            data: DataSettingsGroup(clearMessageCache: clearMessageCache),
            clipboard: FakeRichClipboard(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('stands in the settings frame; no data group, no section', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(find.byType(SettingsPageFrame), findsOneWidget);
    expect(find.byKey(SettingsPage.backKey), findsOneWidget);
    expectChromeText(tester, within: find.byType(SettingsPage));
    await tester.scrollUntilVisible(
      find.byKey(SettingsPage.notesKey),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(SettingsPage.clearMessageCacheKey), findsNothing);
    expect(find.text(TestL10n.en.settingsDataSection), findsNothing);
  });

  testWidgets('the cache row: a burst clears once, a failure is said, and '
      'the next tap tries again', (tester) async {
    final clears = <Completer<void>>[];
    await pumpPage(
      tester,
      clearMessageCache: () {
        clears.add(Completer());
        return clears.last.future;
      },
    );
    final row = find.byKey(SettingsPage.clearMessageCacheKey);
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    String? detail() => tester.widget<SettingsRow>(row).detail;
    final untouched = detail();

    tester.widget<SettingsRow>(row).onTap!
      ..call()
      ..call();
    await tester.pump();
    expect(clears, hasLength(1));
    expect(detail(), TestL10n.en.settingsCacheState('clearing'));

    clears.last.completeError(StateError('locked'));
    await tester.pumpAndSettle();
    expect(detail(), "Couldn't clear. Try again.");
    expect(detail(), isNot(untouched));

    tester.widget<SettingsRow>(row).onTap!();
    await tester.pump();
    clears.last.complete();
    await tester.pumpAndSettle();
    expect(clears, hasLength(2));
    expect(detail(), TestL10n.en.settingsCacheState('cleared'));
  });
}
