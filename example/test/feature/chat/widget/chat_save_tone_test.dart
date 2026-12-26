/// A voice of the chat saved for notifications from its message's menu.
///
/// **Seam:** the real chat screen over the composed dependencies.
library;

import 'package:flutter_test/flutter_test.dart';

import '../../../support/sound_screen_rig.dart';
import '../../../support/test_dependencies.dart';

void main() {
  testWidgets('a voice becomes a tone, which is said over the chat; then it '
      'is not offered again', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    final row = find.text('Save for Notifications');

    Future<void> openMenu() async {
      final rect = tester.getRect(rig.row(58));
      await tester.tapAt(rect.topRight + const Offset(-6, 6));
      await rig.settle();
    }

    await openMenu();
    expect(row, findsOneWidget);
    await tester.tap(row);
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(rig.dependencies.tones.tones.value.single.title, 'Voice message');
    expect(find.text('Sound added'), findsOneWidget);
    await rig.settle(100);

    await openMenu();
    expect(find.text('Reply'), findsOneWidget);
    expect(row, findsNothing);
    await tester.binding.handlePopRoute();
    await rig.settle();
    await rig.leave();
  });
}
