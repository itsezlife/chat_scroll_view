/// A chat's voices on its screen: a press on a row plays it, the row and the
/// bar under the header follow, and the bar's text leads back to the message.
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a press on a voice plays it, the bar comes under the header, '
      'and the mark of an unheard voice goes', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    bool opened(int message) =>
        tester.widget<MessageMediaBubbleLayout>(rig.row(message)).contentOpened;
    expect(opened(58), isFalse);
    expect(find.byType(PlayerBarRow), findsNothing);

    await rig.press(58);

    expect(rig.engines.live, hasLength(1));
    expect(find.byType(PlayerBarRow), findsOneWidget);
    expect(opened(58), isTrue);
    expect(opened(59), isFalse);
    expectChromeText(tester, within: find.byType(PlayerBarRow));

    rig.dependencies.playback.bar.close();
    await rig.settle();
    expect(find.byType(PlayerBarRow), findsNothing);
  });

  testWidgets('a voice that cannot be played says so in the chat', (
    tester,
  ) async {
    final rig = await SoundScreenRig.pump(tester, canPlay: false);

    await rig.press(58);

    expect(find.text("This file can't be played."), findsOneWidget);
    expect(find.byType(PlayerBarRow), findsNothing);
  });
}
