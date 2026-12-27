/// What a sent round video shows from the moment it is over its row until it
/// plays there: its cover, then its clip, and nothing else.
///
/// **Seam:** `ChatScreen` over the composed dependencies with a fake recorder
/// and the app's own video pipeline over an engine whose clip opens when the
/// test says. The screen is read frame by frame.
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show RecordPhase$Idle;
import 'package:mpx_video_decoder/mpx_video_decoder.dart';

import '../../../support/screen_frames.dart';
import '../../../support/sound_screen_rig.dart';

/// The cover of every recording.
const Color _cover = Color(0xFF20C040);

/// The clip's first picture; its red says how far it has played.
const Color _clip = Color(0xFF0028DC);

/// An engine whose one clip opens when [opens] completes: ninety frames of
/// [_clip], redder by one each.
final class _ClipEngine implements VideoEngine {
  final Completer<void> opens = Completer<void>();
  final Map<int, int> _next = {};
  var _ids = 0;

  static const int _frames = 90;

  @override
  Future<VideoClipOpenResult> open(
    VideoSource source, {
    required int width,
    required int height,
  }) async {
    await opens.future;
    final id = ++_ids;
    _next[id] = 0;
    return VideoClipOpened(
      VideoClip(
        id: id,
        info: VideoInfo(
          width: width,
          height: height,
          duration: const Duration(seconds: 3),
          frameRate: 30,
          hasAlpha: false,
        ),
        width: width,
        height: height,
      ),
    );
  }

  @override
  Future<VideoFrameResult> nextFrame(
    VideoClip clip, {
    required Uint8List destination,
  }) async {
    final next = _next[clip.id]!;
    if (next >= _frames) {
      return const VideoFrameResult(VideoFrameStatus.endOfStream);
    }
    _next[clip.id] = next + 1;
    for (var at = 0; at < clip.frameBytes; at += 4) {
      destination[at] = 0xDC;
      destination[at + 1] = 0x28;
      destination[at + 2] = next;
      destination[at + 3] = 0xFF;
    }
    return VideoFrameResult(VideoFrameStatus.frame, (next * 1000 / 30).round());
  }

  @override
  Future<bool> rewind(VideoClip clip) => seek(clip, Duration.zero);

  @override
  Future<bool> seek(VideoClip clip, Duration position) async {
    _next[clip.id] = position.inMilliseconds * 30 ~/ 1000;
    return true;
  }

  @override
  Future<void> close(VideoClip clip) async => _next.remove(clip.id);

  @override
  Future<void> dispose() async => _next.clear();
}

/// One picture of [_cover], encoded.
Future<Uint8List> _encodedCover(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawPaint(Paint()..color = _cover);
      final image = await recorder.endRecording().toImage(64, 64);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return bytes!.buffer.asUint8List();
    }))!;

/// How far [color] is on the way from the cover to the clip, and how far off
/// that way: with anything else in the mix it is off.
({double share, double off}) _wayOf(Color color) {
  double share(double at, double from, double to) => (at - from) / (to - from);
  final green = share(color.g, _cover.g, _clip.g);
  final blue = share(color.b, _cover.b, _clip.b);
  return (share: (green + blue) / 2, off: (green - blue).abs());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final android = TargetPlatformVariant.only(TargetPlatform.android);

  // The clip's first picture is there [opensAt] milliseconds into the flight,
  // and the upload is over [sentAt] after its start.
  Future<void> lands(
    WidgetTester tester, {
    required int opensAt,
    int? sentAt,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final engine = _ClipEngine();
    final rig = await SoundScreenRig.pump(
      tester,
      startVideo: ({required clock, required memoryPressure, textures}) =>
          VideoPlayback.startPixel(
            clock: clock,
            memoryPressure: memoryPressure,
            engineFactory: () async => engine,
          ),
    );
    rig.session.cover = await _encodedCover(tester);

    // Recorded, held, for three seconds, and let go.
    final button = find
        .byKey(const ValueKey<String>(ChatComposerActions.primary))
        .last;
    await tester.tap(button);
    await rig.settle();
    Future<void> wait(int ms) =>
        tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
    // A press right after another one is left out, by the wall clock.
    await wait(450);
    final press = await tester.startGesture(tester.getCenter(button));
    for (
      var i = 0;
      i < 20 && rig.session.phase.value is RecordPhase$Idle;
      i++
    ) {
      await wait(50);
      await rig.settle(1);
    }
    rig.session.record(const Duration(seconds: 3));
    await rig.settle(10);
    final round = ChatRecordScope.maybeOf(tester.element(button))!.round;
    final before = {for (final it in rig.own) it.messageId};
    await press.up();
    for (var i = 0; i < 40 && round.flight.value != RecordFlight.flying; i++) {
      await wait(5);
      await tester.pump(const Duration(milliseconds: 5));
    }
    expect(round.flight.value, RecordFlight.flying);

    var last = (share: 0.0, off: 0.0);
    var red = 0.0;
    for (var at = 0; at < 1200; at += 10) {
      if (at == opensAt) engine.opens.complete();
      if (at == sentAt) await rig.publish();
      // The decoder's work is done in real time.
      await wait(4);
      final frame = await ScreenFrame.take(tester);
      final fresh = rig.own.firstWhere((it) => !before.contains(it.messageId));
      final circle = round.flight.value == RecordFlight.none
          ? tester.getRect(
              find.descendant(
                of: rig.row(fresh.messageId!),
                matching: find.byType(ChatRecordLanding),
              ),
            )
          : round.frame.picture;
      // Off the middle, where a control may be.
      final color = frame.at(
        circle.center - Offset(circle.width / 4, circle.width / 4),
      );
      // Until then the row's picture comes over the camera's last one.
      if (at >= 260) {
        final way = _wayOf(color);
        final reason = 'at $at, ${round.flight.value}: $color, $way, was $last';
        expect(way.off, lessThan(0.06), reason: reason);
        expect(way.share, greaterThan(last.share - 0.04), reason: reason);
        last = way;
        // Played on, and not begun again.
        if (way.share > 0.97) {
          expect(color.r, greaterThanOrEqualTo(red), reason: reason);
          red = color.r;
        }
      }
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(last.share, greaterThan(0.97), reason: 'it plays in the end');
    expect(red * 255, greaterThan(4), reason: 'it plays on');
    await rig.leave();
  }

  group('a sent round video goes from its cover to its clip once', () {
    for (final (moment, opensAt) in [
      ('in the air', 100),
      ('as it comes to its row', 280),
      ('after it is there', 500),
    ]) {
      testWidgets(
        'where the clip opens $moment',
        (tester) => lands(tester, opensAt: opensAt),
        variant: android,
      );
    }

    testWidgets(
      'and goes on where its upload ends',
      (tester) => lands(tester, opensAt: 100, sentAt: 700),
      variant: android,
    );
  });
}
