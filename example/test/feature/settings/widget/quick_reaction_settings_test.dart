/// The settings' rows for the double press and the quick reaction.
///
/// **Seam:** the real settings page over a [QuickReactionSetting].
library;

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/message_settings.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_l10n.dart';
import '../../../support/test_quick_reaction.dart';
import '../../../support/test_reactions.dart';

void main() {
  const heart = Reaction.emoji('❤️');
  const thumb = Reaction.emoji('👍');

  Future<QuickReactionSetting> pump(
    WidgetTester tester, {
    ValueListenable<AvailableReactions>? available,
    Reaction? chosen,
  }) async {
    final store = FakeKeyValueStore();
    final setting = await TestQuickReaction.load(store);
    if (chosen != null) await setting.reaction.set(chosen);
    final emoji = await MessageSettings.largeEmoji.load(store);
    final limit = await MessageSettings.largeEmojiDesktopLimit.load(store);
    final corners = await MessageSettings.corners.load(store);
    addTearDown(emoji.dispose);
    addTearDown(limit.dispose);
    addTearDown(corners.dispose);
    // The whole page, nothing of it under the header.
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: TestL10n.chrome,
            child: ChatWidthTheme(child: child!),
          ),
        ),
        home: SettingsPage(
          groups: SettingsGroups(
            messages: MessageSettingsGroup(
              largeEmoji: emoji,
              largeEmojiDesktopLimit: limit,
              corners: corners,
              quickReaction: setting,
              availableReactions: available ?? TestReactions.bundled.available,
            ),
            data: const DataSettingsGroup(),
            clipboard: FakeRichClipboard(),
          ),
        ),
      ),
    );
    return setting;
  }

  testWidgets('choose what a double press does, and with which reaction', (
    tester,
  ) async {
    final setting = await pump(tester);
    expect(setting.action.value.value, DoublePressAction.react);
    expectChromeText(tester);

    for (final action in [DoublePressAction.nothing, DoublePressAction.reply]) {
      final chip = find.byKey(SettingsChoiceRow.chipKey(action));
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(setting.action.value.value, action);
    }
    final reaction = find.byKey(SettingsChoiceRow.chipKey(heart));
    await tester.tap(reaction);
    await tester.pumpAndSettle();
    expect(setting.reaction.value.value, heart);
  });

  testWidgets(
    'a desktop replies until told otherwise, and may turn the control off',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      final setting = await pump(tester);
      expect(setting.action.value.value, DoublePressAction.reply);
      final row = find.byKey(SettingsPage.quickReactionControlKey);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(setting.control.value.value, isFalse);
    },
  );

  Reaction? selected(WidgetTester tester) => tester
      .widget<SettingsChoiceRow<Reaction>>(
        find.byType(SettingsChoiceRow<Reaction>),
      )
      .selected;

  testWidgets('no reaction to choose before the server has named any; they '
      'come with its answer', (tester) async {
    final available = ValueNotifier(AvailableReactions.none);
    addTearDown(available.dispose);
    await pump(tester, available: available);
    expect(find.byType(SettingsChoiceRow<Reaction>), findsNothing);
    expect(find.text(TestL10n.en.settingsQuickReaction), findsNothing);

    available.value = AvailableReactions(const [thumb, heart]);
    await tester.pump();
    expect(find.byKey(SettingsChoiceRow.chipKey(heart)), findsOneWidget);
    expect(selected(tester), thumb);
  });

  testWidgets('a chosen reaction that left the set reads as the first one, '
      'and as chosen once it is back', (tester) async {
    final available = ValueNotifier(AvailableReactions(const [thumb]));
    addTearDown(available.dispose);
    final setting = await pump(tester, available: available, chosen: heart);
    expect(selected(tester), thumb);
    expect(setting.reaction.value.value, heart);

    available.value = AvailableReactions(const [thumb, heart]);
    await tester.pump();
    expect(selected(tester), heart);
  });

  testWidgets('a chosen reaction the server moved past the first ten is '
      'still a choice', (tester) async {
    final last = TestReactions.bundled.order.last;
    await pump(tester, chosen: last);
    expect(selected(tester), last);
    expect(find.byKey(SettingsChoiceRow.chipKey(last)), findsOneWidget);
  });
}
