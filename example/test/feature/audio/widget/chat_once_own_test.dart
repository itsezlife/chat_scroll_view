/// The user's own message played once: it is over once whom they sent it to
/// opened it, and by nothing they do themselves.
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines;
/// the in-process server is the other person.
library;

import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const gone = 'Expired voice message';

  testWidgets('one nobody opened is as it was when the chat is opened '
      'again', (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      kind: ChatDeliveryKind.privateChat,
      peerReadDelay: const Duration(seconds: 2),
    );
    await rig.sendVoice(playsOnce: true);
    expect(rig.own.single.items.single.lifetime, MediaLifetime.once);
    expect(find.text(gone), findsNothing);

    await rig.leave();
    await rig.elsewhere((_) {});
    await rig.open();

    expect(rig.own, hasLength(1));
    expect(find.text(gone), findsNothing);
    await rig.leave();
  });

  testWidgets('one opened by whom it was sent to while the user plays it '
      'stays on its surface to the end', (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      kind: ChatDeliveryKind.privateChat,
    );
    await rig.sendVoice(playsOnce: true);
    final row = rig.own.single.messageId!;
    await rig.press(row);
    expect(find.byKey(ViewOnceSurface.closeKey), findsOneWidget);

    await rig.elsewhere(
      (server) => server.peerOpens(
        SoundScreenRig.chat,
        server.history(SoundScreenRig.chat).last.id,
      ),
    );

    expect(find.byKey(ViewOnceSurface.closeKey), findsOneWidget);
    expect(find.text(gone), findsNothing);
    expect(rig.engines.live, hasLength(1));
    rig.engines.live.single.advance(const Duration(minutes: 1));
    await rig.settle(40);
    expect(find.byKey(ViewOnceSurface.closeKey), findsNothing);
    expect(find.text(gone), findsOneWidget);
    await rig.leave();
  });

  testWidgets('played to its end by the user it stays, and nobody hears of it; '
      'whom it was sent to opens it, and it is over', (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      kind: ChatDeliveryKind.privateChat,
    );
    await rig.sendVoice(playsOnce: true);
    final sent = rig.server.history(SoundScreenRig.chat).last.id;
    await rig.press(rig.own.single.messageId!);
    // It is longer than its message says.
    rig.engines.live.single.advance(const Duration(minutes: 1));
    await rig.settle(40);
    await rig.elsewhere((_) {});

    expect(find.byKey(ViewOnceSurface.closeKey), findsNothing);
    expect(rig.own, hasLength(1));
    expect(find.text(gone), findsNothing);
    expect(rig.server.isContentOpened(SoundScreenRig.chat, sent), isFalse);

    await rig.elsewhere((server) => server.peerOpensOnce(SoundScreenRig.chat));
    expect(rig.own, isEmpty);
    expect(find.text(gone), findsOneWidget);
    await rig.leave();
  });

  testWidgets("it is over by the user's own playing where their settings "
      'count it', (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      kind: ChatDeliveryKind.privateChat,
    );
    await rig.sendVoice(playsOnce: true);
    await tester.runAsync(
      () => rig.dependencies.playback.onceSettings.ownCounts!.set(true),
    );
    await rig.press(rig.own.single.messageId!);
    rig.engines.live.single.advance(const Duration(minutes: 1));
    await rig.settle(40);

    expect(rig.own, isEmpty);
    expect(find.text(gone), findsOneWidget);
    await rig.leave();
  });
}
