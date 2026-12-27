/// Whose voices were listened to, as the rows of an open chat say it.
///
/// | Who listens | The row |
/// | --- | --- |
/// | the user, here | its mark goes, the server is told |
/// | the user, on another device | its mark goes |
/// | whom the user sent it to | the user's own row's mark goes |
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines;
/// the in-process server is the other device and the other person.
library;

import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  bool isOpened(SoundScreenRig rig, int message) => rig.tester
      .widget<MessageMediaView>(
        find.descendant(
          of: rig.row(message),
          matching: find.byType(MessageMediaView),
        ),
      )
      .contentOpened;

  testWidgets('a voice played here loses its mark, and the server is told of '
      'it', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    await rig.elsewhere((_) {});
    expect(rig.server.openedIn(SoundScreenRig.chat), isEmpty);

    await rig.press(58);
    await rig.elsewhere((_) {});

    expect((isOpened(rig, 58), isOpened(rig, 59)), (true, false));
    expect(rig.server.openedIn(SoundScreenRig.chat).keys, {58});
    rig.dependencies.playback.bar.close();
    await rig.leave();
  });

  testWidgets('a voice under one that was not sent, whose row is not its id on '
      'the server, is told by the server\'s', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    final press = await tester.startGesture(
      tester.getCenter(
        find.byKey(const ValueKey<String>(ChatComposerActions.primary)).last,
      ),
    );
    await rig.settle(8);
    rig.session.record(const Duration(seconds: 3));
    await press.up();
    await rig.settle(30);
    await rig.failLast();
    final unsent = rig.own.single.messageId!;

    final sound = rig.voiceOfPeer();
    await rig.elsewhere(
      (server) => server.postPeer(
        SoundScreenRig.chat,
        body: '',
        media: {'item:0': const OutgoingMediaItemCodec().encode(sound)},
      ),
    );
    final stored = rig.server.history(SoundScreenRig.chat).single.id;
    final row = tester
        .widgetList<MessageMediaBubbleLayout>(
          find.byType(MessageMediaBubbleLayout),
        )
        .map((bubble) => bubble.messageId!)
        .firstWhere((id) => id > 59 && id != unsent);
    expect(row, isNot(stored));
    expect(isOpened(rig, row), isFalse);

    await rig.press(row);
    await rig.elsewhere((_) {});

    expect(rig.server.openedIn(SoundScreenRig.chat).keys, {stored});
    expect(isOpened(rig, row), isTrue);
    rig.dependencies.playback.bar.close();
    await rig.leave();
  });

  testWidgets('a voice heard on another device loses its mark here, the ones '
      'not heard keep it', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    expect((isOpened(rig, 58), isOpened(rig, 59)), (false, false));

    await rig.elsewhere(
      (server) => server.openContent(SoundScreenRig.chat, [58]),
    );

    expect((isOpened(rig, 58), isOpened(rig, 59)), (true, false));
    await rig.leave();
  });

  testWidgets('the user\'s own voice has the mark until whom they sent it to '
      'heard it', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    final press = await tester.startGesture(
      tester.getCenter(
        find.byKey(const ValueKey<String>(ChatComposerActions.primary)).last,
      ),
    );
    await rig.settle(8);
    rig.session.record(const Duration(seconds: 3));
    await press.up();
    await rig.settle(30);
    await rig.publish();
    final row = rig.own.single.messageId!;
    final stored = rig.server.history(SoundScreenRig.chat).single.id;
    expect(isOpened(rig, row), isFalse);

    await rig.elsewhere(
      (server) => server.peerOpens(SoundScreenRig.chat, stored),
    );

    expect(isOpened(rig, row), isTrue);
    await rig.leave();
  });
}
