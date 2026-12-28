/// A chat's own notification sound, chosen from its header's menu.
///
/// **Seam:** the real chat screen over the composed dependencies.
library;

import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_ui/chat_ui.dart' show SoundPickerSurface;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeMenuRow;
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/sound_screen_rig.dart';
import '../../../support/test_dependencies.dart';

void main() {
  testWidgets('the menu opens the choice, which is kept for this chat alone', (
    tester,
  ) async {
    final rig = await SoundScreenRig.pump(tester);
    await tester.tap(find.byKey(ChatHeader.menuKey));
    await rig.settle();
    await tester.tap(find.byKey(ChromeMenuRow.keyOf('sound')));
    await rig.settle();

    final picker = find.byType(SoundPickerSurface);
    expect(picker, findsOneWidget);
    expect(
      find.descendant(of: picker, matching: find.text('Ada')),
      findsOneWidget,
    );
    expectChromeText(tester, within: picker);

    await tester.tap(
      find.byKey(SoundPickerSurface.rowKey(const NoticeSound.none())),
    );
    await rig.settle();
    await tester.binding.handlePopRoute();
    await rig.settle();

    final sounds = rig.dependencies.notices.settings.value.value.sounds;
    expect(sounds.chats, hasLength(1));
    expect(sounds.chats.values.single, const NoticeSound.none());
    expect(picker, findsNothing);
    await rig.leave();
  });
}
