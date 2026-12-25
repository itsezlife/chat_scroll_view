/// The settings' rows for the double press and the quick reaction.
///
/// **Seam:** the real settings page over a [QuickReactionSetting].
library;

import 'package:chat_scroll_view_example/src/feature/app/widget/demo_chat_theme.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/large_emoji_setting.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/message_corner_setting.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const heart = Reaction.emoji('❤️');

  Future<QuickReactionSetting> pump(WidgetTester tester) async {
    final store = FakeKeyValueStore();
    final setting = await QuickReactionSetting.load(store);
    final emoji = await LargeEmojiSetting.load(store);
    final corners = await MessageCornerSetting.load(store);
    addTearDown(setting.dispose);
    addTearDown(emoji.dispose);
    addTearDown(corners.dispose);
    // The whole page, nothing of it under the header.
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: DemoChatTheme(child: child!),
        ),
        home: SettingsPage(
          largeEmoji: emoji,
          messageCorners: corners,
          clipboard: FakeRichClipboard(),
          quickReaction: setting,
        ),
      ),
    );
    return setting;
  }

  testWidgets('choose what a double press does, and with which reaction', (
    tester,
  ) async {
    final setting = await pump(tester);
    expect(setting.action.value, DoublePressAction.react);
    expectChromeText(tester);

    for (final action in [DoublePressAction.nothing, DoublePressAction.reply]) {
      final chip = find.byKey(SettingsChoiceRow.chipKey(action));
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(setting.action.value, action);
    }
    final reaction = find.byKey(SettingsChoiceRow.chipKey(heart));
    await tester.tap(reaction);
    await tester.pumpAndSettle();
    expect(setting.reaction.value, heart);
  });

  testWidgets(
    'a desktop replies until told otherwise, and may turn the control off',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      final setting = await pump(tester);
      expect(setting.action.value, DoublePressAction.reply);
      final row = find.byKey(SettingsPage.quickReactionControlKey);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(setting.control.value, isFalse);
    },
  );
}
