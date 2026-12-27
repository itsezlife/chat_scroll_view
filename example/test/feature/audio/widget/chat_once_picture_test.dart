/// A photo opened once: a press opens it in a viewer of its own, once that is
/// closed its message says that it is over, and nothing takes it out of the
/// chat.
///
/// **Seam:** `ChatScreen` over the composed dependencies.
library;

import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show MediaLifetime;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_ui/mpx_ui.dart' show MediaViewer;

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const gone = 'Photo has expired';
  final back = find.byKey(const ValueKey('mpx-viewer-back'));

  Future<SoundScreenRig> pump(WidgetTester tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      endsInPicture: MediaLifetime.once,
    );
    await rig.transfers();
    return rig;
  }

  Future<void> tap(WidgetTester tester, SoundScreenRig rig) async {
    await tester.tapAt(
      tester.getRect(rig.row(59)).topCenter + const Offset(0, 60),
    );
    await rig.settle();
  }

  testWidgets('it opens in its own viewer, and is over once that is closed', (
    tester,
  ) async {
    final rig = await pump(tester);
    expect(find.text(gone), findsNothing);
    await tap(tester, rig);
    expect(find.byKey(ViewOncePictureSurface.markKey), findsOneWidget);
    expect(find.text('Self-destructing photo'), findsOneWidget);
    expect(
      rig.dependencies.playback.once!.value.request?.kind,
      ViewOnceKind.photo,
    );
    expectChromeText(tester, within: find.byType(MediaViewer));
    await rig.elsewhere((_) {});
    expect(rig.server.openedIn(SoundScreenRig.chat), {59});

    await tester.tap(back);
    await rig.settle(40);
    expect(find.byType(MediaViewer), findsNothing);
    expect(find.text(gone), findsOneWidget);
    expect(rig.row(59), findsNothing);
    expect(
      rig.dependencies.playback.spent.has(SoundScreenRig.chat, 59),
      isTrue,
    );
    await rig.leave();
  });

  testWidgets('a burst of presses opens one viewer', (tester) async {
    final rig = await pump(tester);
    final at = tester.getRect(rig.row(59)).topCenter + const Offset(0, 60);
    for (var press = 0; press < 4; press++) {
      await tester.tapAt(at);
    }
    await rig.settle();
    expect(find.byType(MediaViewer), findsOneWidget);
    await tester.tap(back);
    await rig.settle(40);
    expect(find.byType(MediaViewer), findsNothing);
    await rig.leave();
  });

  testWidgets('the user looks at their own as often as they like, and nobody '
      'hears of it; whom it was sent to opens it, and it is over', (
    tester,
  ) async {
    final rig = await SoundScreenRig.pump(
      tester,
      kind: ChatDeliveryKind.privateChat,
    );
    await rig.sendPhotoOnce();
    await rig.transfers();
    final sent = rig.server.history(SoundScreenRig.chat).last.id;
    for (var time = 0; time < 2; time++) {
      final row = rig.own.single;
      expect(row.items.single.lifetime, MediaLifetime.once);
      await tester.tapAt(
        tester.getRect(rig.row(row.messageId!)).topCenter + const Offset(0, 60),
      );
      await rig.settle();
      expect(find.byKey(ViewOncePictureSurface.markKey), findsOneWidget);
      await tester.tap(back);
      await rig.settle(40);
      expect(find.byType(MediaViewer), findsNothing);
      // The rows take one press in a while, by the real clock.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
    }
    expect(find.text(gone), findsNothing);
    expect(rig.server.isContentOpened(SoundScreenRig.chat, sent), isFalse);

    await rig.elsewhere((server) => server.peerOpensOnce(SoundScreenRig.chat));
    expect(rig.own, isEmpty);
    expect(find.text(gone), findsOneWidget);
    await rig.leave();
  });

  testWidgets('one opened on another device is over here too', (tester) async {
    final rig = await pump(tester);
    await rig.elsewhere(
      (server) => server.openContent(SoundScreenRig.chat, [59]),
    );
    expect(find.text(gone), findsOneWidget);
    await rig.leave();
  });
}
