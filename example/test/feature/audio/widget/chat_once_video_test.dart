/// A video opened once, at the end of its first pass: the viewer closes by
/// itself where the pass took its content, and its row says so.
///
/// **Seam:** `ChatScreen` over the composed dependencies; the viewer plays on
/// a fake player.
library;

import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/testing.dart';
import 'package:mpx_ui/mpx_ui.dart' show MediaViewer;

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const gone = 'Video has expired';
  const length = Duration(seconds: 12);

  Future<(SoundScreenRig, FakePlayerBackend)> pump(WidgetTester tester) async {
    final videos = FakePlayerBackend(duration: length);
    final rig = await SoundScreenRig.pump(
      tester,
      kind: ChatDeliveryKind.privateChat,
      videos: videos,
    );
    return (rig, videos);
  }

  Future<void> tap(WidgetTester tester, SoundScreenRig rig, int row) async {
    await tester.tapAt(tester.getCenter(rig.row(row)));
    await rig.settle();
    expect(find.byKey(ViewOncePictureSurface.markKey), findsOneWidget);
  }

  Future<void> plays(
    SoundScreenRig rig,
    FakePlayerBackend videos,
    Duration time,
  ) async {
    videos.live.last.advance(time);
    await rig.settle(40);
  }

  Future<int> send(SoundScreenRig rig) async {
    await rig.sendPhotoOnce(isVideo: true);
    await rig.transfers();
    return rig.own.single.messageId!;
  }

  testWidgets("the user's own, where their settings count it", (tester) async {
    final (rig, videos) = await pump(tester);
    final row = await send(rig);
    await tester.runAsync(
      () => rig.dependencies.playback.onceSettings.ownCounts!.set(true),
    );
    await tap(tester, rig, row);
    await plays(rig, videos, const Duration(seconds: 11));
    expect(find.byType(MediaViewer), findsOneWidget);
    expect(find.text(gone, skipOffstage: false), findsNothing);
    await plays(rig, videos, const Duration(seconds: 2));
    expect(find.byType(MediaViewer), findsNothing);
    expect(rig.own, isEmpty);
    expect(find.text(gone), findsOneWidget);
    await rig.leave();
  });

  testWidgets("the user's own that someone else opened meanwhile", (
    tester,
  ) async {
    final (rig, videos) = await pump(tester);
    final row = await send(rig);
    await tap(tester, rig, row);
    await rig.elsewhere((server) => server.peerOpensOnce(SoundScreenRig.chat));
    expect(find.byType(MediaViewer), findsOneWidget);
    expect(find.text(gone, skipOffstage: false), findsNothing);
    await plays(rig, videos, const Duration(seconds: 13));
    expect(find.byType(MediaViewer), findsNothing);
    expect(find.text(gone), findsOneWidget);
    await rig.leave();
  });

  testWidgets("the user's own that nobody opened starts again", (tester) async {
    final (rig, videos) = await pump(tester);
    final row = await send(rig);
    await tap(tester, rig, row);
    await plays(rig, videos, const Duration(seconds: 13));
    expect(find.byType(MediaViewer), findsOneWidget);
    expect(videos.live.last.state.value.playing, isTrue);
    await tester.binding.handlePopRoute();
    await rig.settle(40);
    expect(find.byType(MediaViewer), findsNothing);
    expect(rig.own, hasLength(1));
    await rig.leave();
  });

  testWidgets("someone else's", (tester) async {
    final (rig, videos) = await pump(tester);
    await rig.elsewhere(
      (server) => server.postPeer(
        SoundScreenRig.chat,
        body: '',
        media: {
          'item:0': const OutgoingMediaItemCodec().encode(
            OutgoingMediaItem(
              mediaKey: rig.dependencies.account.outbox.media.mint(),
              kind: MediaItemKind.video,
              width: 1280,
              height: 720,
              duration: length,
              lifetime: MediaLifetime.once,
            ),
          ),
        },
      ),
    );
    final row = rig.server.history(SoundScreenRig.chat).last.id;
    await tap(tester, rig, row);
    await plays(rig, videos, const Duration(seconds: 13));
    expect(find.byType(MediaViewer), findsNothing);
    expect(find.text(gone), findsOneWidget);
    await rig.leave();
  });
}
