/// A chat's voices on its screen: a press on a row plays it, the row and the
/// bar under the header follow, and the bar's text leads back to the message.
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/testing.dart' show RecordingDiagnostics;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart'
    show BindingOp, MediaStatusIcon, MpxEventLevel, SoundPlatform;
import 'package:mpx_core/testing.dart' as mpx show RecordingDiagnostics;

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

  testWidgets('a voice only the server has is downloaded, and plays', (
    tester,
  ) async {
    final rig = await SoundScreenRig.pump(tester, onServer: true);
    await rig.transfers();
    expect(rig.control(58).icon, MediaStatusIcon.play);
    expect(rig.control(59).icon, MediaStatusIcon.play);

    await rig.press(58);
    await rig.transfers();
    expect(rig.control(58).icon, MediaStatusIcon.pause);
    rig.dependencies.playback.bar.close();
    await rig.leave();
  });

  testWidgets('a voice the server did not give is asked for again by a press '
      'on its arrow', (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      onServer: true,
      refusals: {ChatServerRequest.file: 'not_now'},
    );
    await rig.transfers();
    expect(rig.control(58).icon, MediaStatusIcon.download);

    // Refused once more: the press is heard, asks again, and both are told.
    final pressed = RecordingDiagnostics.install();
    final media = mpx.RecordingDiagnostics.install();
    await rig.press(58);
    await rig.transfers();
    expect(
      pressed.whereOp(MediaOp.hit).map((event) => event.fields['outcome']),
      [MediaHitOutcome.download],
    );
    final failed = media.whereOp(BindingOp.attemptFailed);
    expect(failed, hasLength(1));
    expect(failed.single.level, MpxEventLevel.warning);
    expect(rig.control(58).icon, MediaStatusIcon.download);

    rig.server.requests.refusals.clear();
    // A press soon after another is a burst, by the real clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    await rig.press(58);
    await rig.transfers();

    expect(rig.control(58).icon, MediaStatusIcon.play);
    await rig.leave();
  });

  testWidgets('the full player does what the chat does with its track, and '
      'leads to its message', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    await rig.press(58);
    final full = rig.dependencies.playback.full;
    expect(
      full.actionsOf(rig.dependencies.playback.player.voice.state.value.item!),
      containsAll([FullPlayerAction.showInChat, FullPlayerAction.save]),
    );
    rig.dependencies.playback.bar.close();
    await rig.leave();
  });

  testWidgets('on a desktop the floating round video stays in the list between '
      'the bars', (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      platform: SoundPlatform.desktop,
    );
    final area = rig.dependencies.playback.floatAreas.areas.single;
    final screen = tester.getRect(find.byType(ChatScreen));
    expect(area.isMain, isTrue);
    expect(area.rect.width, screen.width);
    expect(area.rect.top, greaterThan(screen.top + 40));
    expect(area.rect.bottom, lessThan(screen.bottom - 40));

    await rig.press(58);
    expect(
      rig.dependencies.playback.floatAreas.areas.single.rect.top,
      greaterThan(area.rect.top),
      reason: 'the bar took its place',
    );
    rig.dependencies.playback.bar.close();
    await rig.leave();
    expect(rig.dependencies.playback.floatAreas.areas, isEmpty);
  });

  for (final platform in [SoundPlatform.desktop, SoundPlatform.android]) {
    final isShown = platform == SoundPlatform.desktop;
    testWidgets('V-16 ${platform.name}: a take heard before it is sent is '
        '${isShown ? 'in the bar' : 'not in the bar'}', (tester) async {
      final rig = await SoundScreenRig.pump(tester, platform: platform);
      expect(rig.session.start(SoundScreenRig.chat), isTrue);
      await rig.settle(2);
      rig.session
        ..lock()
        ..record(const Duration(seconds: 6))
        ..stopToPreview();
      await rig.settle(4);
      expect(find.byType(PlayerBarRow), findsNothing);

      rig.session.playPreview();
      await rig.settle(8);
      expect(
        find.byType(PlayerBarRow),
        isShown ? findsOneWidget : findsNothing,
      );
      if (isShown) expect(find.textContaining('You'), findsWidgets);

      rig.session.cancel();
      await rig.settle();
      expect(find.byType(PlayerBarRow), findsNothing);
      await rig.leave();
    });
  }

  testWidgets('a voice that cannot be played says so in the chat', (
    tester,
  ) async {
    final rig = await SoundScreenRig.pump(tester, canPlay: false);

    await rig.press(58);

    expect(find.text("This file can't be played."), findsOneWidget);
    expect(find.byType(PlayerBarRow), findsNothing);
  });
}
