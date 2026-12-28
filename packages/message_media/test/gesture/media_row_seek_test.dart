/// The drag that moves an item's position on its row: what the player is
/// sent and what the row shows meanwhile, on the voice row's waveform and on
/// the audio row's seek line, per platform.
///
/// **Seam:** `MessageMediaView` rows of a mounted `ChatScrollView` under a
/// `MediaItemPlaybackScope` with `FakeMediaItemPlayback`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionPolicy;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/src/paint/media_seek_drag.dart';
import 'package:mpx_core/mpx_core.dart'
    show AssetStage, MediaStatusControl, MediaStatusIcon;

import '../support/row_chat.dart';

const _id = MediaItemId('a');
const _length = Duration(seconds: 20);

const _android = MessageMediaPolicy.android();
const _ios = MessageMediaPolicy.ios();
const _desktop = MessageMediaPolicy.desktop();
final _web = MessageMediaPolicy.web(platform: TargetPlatform.macOS);

/// A player that has not moved yet.
class _LatePlayback extends Fake implements MediaItemPlayback {
  _LatePlayback(MediaPlaybackState state) : state = ValueNotifier(state);

  final ValueNotifier<MediaPlaybackState> state;

  @override
  ValueNotifier<MediaPlaybackState> stateOf(MediaItemId id) => state;

  @override
  void seek(MediaItemId id, double fraction) {}

  @override
  void beginScrub(MediaItemId id, {bool pauses = false}) {}

  @override
  void endScrub(MediaItemId id, {bool plays = false}) {}
}

void main() {
  late RowChat chat;
  setUp(() => chat = RowChat(length: _length));

  Future<void> show(
    WidgetTester tester,
    MessageMediaPolicy policy, {
    MediaItem? item,
    int count = 1,
    TextDirection direction = TextDirection.ltr,
    ChatSelectionPolicy selection = const ChatSelectionPolicy.mobile(),
  }) async {
    await chat.pump(
      tester,
      items: [item ?? MediaItemFixtures.voice(id: 'a', duration: _length)],
      policy: policy,
      count: count,
      direction: direction,
      selectionPolicy: selection,
    );
    chat.producer.attempts.last.advance(AssetStage.full);
    await tester.pump(const Duration(seconds: 1));
  }

  Rect bars(WidgetTester tester) =>
      tester.getRect(find.byType(MediaWaveformView).last);

  Offset at(WidgetTester tester, double share) {
    final rect = bars(tester);
    return Offset(rect.left + rect.width * share, rect.center.dy);
  }

  /// The share the bars show.
  double shown(WidgetTester tester) => tester
      .widget<MediaWaveformView>(find.byType(MediaWaveformView).last)
      .state
      .value
      .fractionOf(_length);

  /// The intents since the last call: a name, and a place to a hundredth.
  var read = 0;
  setUp(() => read = 0);
  List<Object> sent() {
    final all = chat.playback.intents.skip(read).toList();
    read = chat.playback.intents.length;
    return [
      for (final (:name, id: _, :value) in all)
        value is double
            ? (name, (value * 100).round() / 100)
            : value == true
            ? '$name!'
            : name,
    ];
  }

  Future<void> play(WidgetTester tester, {int seconds = 5}) async {
    chat.playback
      ..toggle(_id)
      ..tick(Duration(seconds: seconds));
    await tester.pump();
    sent();
  }

  /// Ends the test with nothing that moves.
  Future<void> rest(WidgetTester tester) async {
    chat.playback.put(_id, const MediaPlaybackState.idle());
    await tester.pumpAndSettle();
  }

  group('P-26 the finger', () {
    testWidgets('android: moves the position by as much as it moved since its '
        'press; the player hears of it once, at the end', (tester) async {
      await show(tester, _android);
      await play(tester);
      final step = bars(tester).width / 10;
      final finger = await tester.startGesture(at(tester, 0.6));
      await finger.moveBy(const Offset(12, 0));
      expect(sent(), isEmpty);
      await finger.moveBy(Offset(step * 2 - 12, 0));
      expect(sent(), ['beginScrub']);
      expect(shown(tester), closeTo(0.45, 0.001));
      await finger.moveBy(Offset(step, 40));
      expect(shown(tester), closeTo(0.55, 0.001));
      expect(sent(), isEmpty);
      expect(find.text('00:05'), findsOneWidget);
      await finger.up();
      expect(sent(), [('seek', 0.55), 'endScrub']);
      expect(shown(tester), closeTo(0.55, 0.001));
      expect(find.text('00:11'), findsNothing);
      await tester.pump();
      expect(find.text('00:11'), findsOneWidget);
      await rest(tester);
    });

    testWidgets('ios: the same from the slop on', (tester) async {
      await show(tester, _ios);
      await play(tester);
      final step = bars(tester).width / 10;
      final finger = await tester.startGesture(at(tester, 0.6));
      await finger.moveBy(Offset(step * 2, 0));
      expect(sent(), ['beginScrub']);
      expect(shown(tester), closeTo(0.25, 0.001));
      await finger.moveBy(Offset(-step, 0));
      expect(shown(tester), closeTo(0.15, 0.001));
      await finger.up();
      expect(sent(), [('seek', 0.15), 'endScrub']);
      await rest(tester);
    });

    testWidgets('web: a finger drags too, under itself, while it plays', (
      tester,
    ) async {
      await show(tester, _web);
      await play(tester);
      final finger = await tester.startGesture(at(tester, 0.3));
      await finger.moveTo(at(tester, 0.6));
      expect(shown(tester), closeTo(0.6, 0.001));
      await finger.up();
      expect(sent(), ['beginScrub', ('seek', 0.6), 'endScrub']);
      await rest(tester);
    });

    testWidgets('never past the ends', (tester) async {
      await show(tester, _android);
      await play(tester);
      final finger = await tester.startGesture(at(tester, 0.9));
      await finger.moveTo(at(tester, -3));
      expect(shown(tester), 0);
      await finger.moveTo(at(tester, 4));
      expect(shown(tester), 1);
      await finger.up();
      expect(sent().last, 'endScrub');
      await rest(tester);
    });

    testWidgets('a pointer taken away moves nothing', (tester) async {
      await show(tester, _android);
      await play(tester);
      final finger = await tester.startGesture(at(tester, 0.2));
      await finger.moveTo(at(tester, 0.8));
      await finger.cancel();
      expect(sent(), ['beginScrub', 'endScrub']);
      expect(shown(tester), closeTo(0.25, 0.001));
      await rest(tester);
    });
  });

  group('P-25 an idle row', () {
    testWidgets('android: keeps the place, and the next start begins there', (
      tester,
    ) async {
      await show(tester, _android);
      final finger = await tester.startGesture(at(tester, 0.1));
      await finger.moveTo(at(tester, 0.5));
      await finger.up();
      expect(sent(), ['beginScrub', ('seek', 0.4), 'endScrub']);
      await tester.pump(const Duration(seconds: 1));
      expect(shown(tester), closeTo(0.4, 0.001));
      chat.playback.toggle(_id);
      expect(
        chat.playback.stateOf(_id).value.fractionOf(_length),
        closeTo(0.4, 0.001),
      );
      await rest(tester);
    });

    for (final (name, policy) in [('ios', _ios), ('desktop', _desktop)]) {
      testWidgets('$name: has no position to move', (tester) async {
        await show(tester, policy);
        await tester.dragFrom(at(tester, 0.1), const Offset(60, 0));
        expect(sent(), isEmpty);
        await rest(tester);
      });
    }

    testWidgets('one heard once is never moved', (tester) async {
      await show(
        tester,
        _android,
        item: MediaItemFixtures.voice(
          id: 'a',
          duration: _length,
          lifetime: MediaLifetime.once,
        ),
      );
      await tester.dragFrom(at(tester, 0.1), const Offset(60, 0));
      expect(sent(), isEmpty);
      await rest(tester);
    });
  });

  group('P-26 the mouse', () {
    const byMouse = ChatSelectionPolicy.desktop();

    Future<TestGesture> press(WidgetTester tester, double share) =>
        tester.startGesture(at(tester, share), kind: PointerDeviceKind.mouse);

    testWidgets('desktop: the press holds and silences, the clock follows, '
        'the control still shows that it plays; the end moves it and it '
        'plays on', (tester) async {
      await show(tester, _desktop, selection: byMouse);
      await play(tester);
      final mouse = await press(tester, 0.5);
      expect(sent(), ['beginScrub!']);
      await tester.pump();
      expect(find.text('0:10 / 0:20'), findsOneWidget);
      expect(
        tester
            .widget<MediaStatusControl>(find.byType(MediaStatusControl))
            .status
            ?.icon,
        MediaStatusIcon.pause,
      );
      await mouse.moveTo(at(tester, 0.75));
      await tester.pump();
      expect(find.text('0:15 / 0:20'), findsOneWidget);
      expect(sent(), isEmpty);
      await mouse.up();
      expect(sent(), [('seek', 0.75), 'endScrub!']);
      expect(
        (chat.playback.stateOf(_id).value as MediaPlaybackState$Active).phase,
        MediaPlaybackPhase.playing,
      );
      await rest(tester);
    });

    testWidgets('desktop: the time under it shows while it is over the bars '
        'of the item that plays', (tester) async {
      await show(tester, _desktop, selection: byMouse);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(at(tester, 0.5));
      await tester.pump();
      expect(find.text('0:20'), findsOneWidget);
      await play(tester);
      await mouse.moveTo(at(tester, 0.75));
      await tester.pump();
      expect(find.text('0:15 / 0:20'), findsOneWidget);
      expect(shown(tester), closeTo(0.25, 0.001));
      expect(sent(), isEmpty);
      await mouse.moveTo(at(tester, 0.75) + const Offset(0, 200));
      await tester.pump();
      expect(find.text('0:05 / 0:20'), findsOneWidget);
      await rest(tester);
    });

    testWidgets('web: the player follows the drag, silent until its end', (
      tester,
    ) async {
      await show(tester, _web, selection: byMouse);
      final mouse = await press(tester, 0.25);
      await mouse.moveTo(at(tester, 0.5));
      await mouse.moveTo(at(tester, 0.75));
      await mouse.up();
      expect(sent(), [
        'beginScrub!',
        ('seek', 0.25),
        ('seek', 0.5),
        ('seek', 0.75),
        'endScrub!',
      ]);
      await rest(tester);
    });

    testWidgets('a burst of clicks leaves no hold behind, and is no toggle', (
      tester,
    ) async {
      await show(tester, _desktop, selection: byMouse);
      await play(tester);
      for (var click = 0; click < 6; click++) {
        final mouse = await press(tester, 0.5);
        await mouse.up();
        await tester.pump(const Duration(milliseconds: 40));
      }
      final heard = sent();
      expect(heard.where((it) => it == 'beginScrub!'), hasLength(6));
      expect(heard.where((it) => it == 'endScrub!'), hasLength(6));
      expect(heard, isNot(contains('toggle')));
      await rest(tester);
    });
  });

  group('V-29 the drag among the others', () {
    testWidgets('a vertical move scrolls the list', (tester) async {
      await show(tester, _android, count: 30);
      chat.controller.jumpTo(29);
      await tester.pumpAndSettle();
      final row = find
          .byType(MediaWaveformView)
          .evaluate()
          .map((it) => tester.getRect(find.byWidget(it.widget)))
          .firstWhere((it) => it.top > 200 && it.bottom < 400);
      final position = chat.controller.anchorPixelOffset;
      final finger = await tester.startGesture(row.center);
      await finger.moveBy(const Offset(3, 30));
      await finger.moveBy(const Offset(50, 30));
      await tester.pump();
      expect(chat.controller.anchorPixelOffset, isNot(position));
      await finger.up();
      await tester.pump(const Duration(seconds: 2));
      expect(sent(), isEmpty);
      await rest(tester);
    });

    testWidgets('a press that stays selects the message; then a drag is '
        "the list's", (tester) async {
      await show(tester, _android);
      final finger = await tester.startGesture(at(tester, 0.5));
      await tester.pump(const Duration(milliseconds: 600));
      expect(chat.selection.selectedIds, {0});
      await finger.moveBy(const Offset(60, 0));
      await finger.up();
      await tester.dragFrom(at(tester, 0.3), const Offset(60, 0));
      expect(sent(), isEmpty);
      await rest(tester);
    });

    testWidgets('up without a drag plays, as the rest of the row', (
      tester,
    ) async {
      await show(tester, _android);
      await tester.tapAt(at(tester, 0.5));
      expect(sent(), ['toggle']);
      await rest(tester);
    });

    testWidgets('a row that goes while it is held lets go of the player', (
      tester,
    ) async {
      await show(tester, _android);
      await play(tester);
      final finger = await tester.startGesture(at(tester, 0.2));
      await finger.moveTo(at(tester, 0.8));
      await tester.pumpWidget(const SizedBox());
      expect(sent(), ['beginScrub', 'endScrub']);
      await finger.up();
      expect(sent(), isEmpty);
    });

    testWidgets('an item that ended meanwhile is not moved where only one '
        'that plays can be', (tester) async {
      await show(tester, _ios);
      await play(tester);
      final finger = await tester.startGesture(at(tester, 0.2));
      await finger.moveTo(at(tester, 0.8));
      chat.playback.put(_id, const MediaPlaybackState.idle());
      await finger.up();
      expect(sent(), ['beginScrub', 'endScrub']);
      await rest(tester);
    });
  });

  testWidgets('the row stays where it was let go until the player is there, '
      'and no longer than the policy says', (tester) async {
    const state = MediaPlaybackState.active(
      MediaPlaybackPhase.playing,
      position: Duration(seconds: 5),
      duration: _length,
    );
    for (final arrives in [true, false]) {
      final player = _LatePlayback(state);
      final session = MediaSeekSession()
        ..begin(
          _id,
          press: 0.5,
          pointer: 0.5,
          seek: const MediaRowSeek(reach: MediaSeekReach.always),
          playback: player,
          total: _length,
        )
        ..end(cancelled: false);
      await tester.pump(const Duration(milliseconds: 150));
      expect(session.isHeld.value, isFalse);
      expect(session.hold.value?.share, 0.5);
      if (arrives) {
        player.state.value = state.at(0.505, _length);
      } else {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(session.hold.value, isNull);
      session.dispose();
    }
  });

  testWidgets('right to left the start is at the right', (tester) async {
    await show(tester, _ios, direction: TextDirection.rtl);
    final mirrored = tester
        .widget<MediaWaveformView>(find.byType(MediaWaveformView))
        .mirrored;
    await play(tester);
    final finger = await tester.startGesture(at(tester, 0.5));
    final step = bars(tester).width / 10;
    await finger.moveBy(Offset(step * 2, 0));
    await finger.moveBy(Offset(step * (mirrored ? -1 : 1), 0));
    expect(shown(tester), closeTo(0.35, 0.001));
    await finger.up();
    await rest(tester);
  });

  group('an audio row', () {
    MediaItem song() => MediaItemFixtures.audio(id: 'a', duration: _length);

    Rect line(WidgetTester tester) =>
        tester.getRect(find.byKey(const ValueKey('audio-seek')));

    double fraction(WidgetTester tester) => tester
        .widget<MediaSeekBar>(find.byType(MediaSeekBar))
        .state
        .value
        .fractionOf(_length);

    testWidgets('android: a finger drags the line under itself', (
      tester,
    ) async {
      await show(tester, _android, item: song());
      await play(tester);
      await tester.pump(const Duration(seconds: 1));
      final rect = line(tester);
      final finger = await tester.startGesture(
        rect.centerLeft + const Offset(4, 0),
      );
      await finger.moveTo(rect.center);
      expect(fraction(tester), closeTo(0.5, 0.001));
      await finger.up();
      expect(sent(), ['beginScrub', ('seek', 0.5), 'endScrub']);
      await rest(tester);
    });

    testWidgets('the thumb grows in its own time under a finger that does '
        'not stop', (tester) async {
      await show(tester, _android, item: song());
      await play(tester);
      await tester.pumpAndSettle();
      final rect = line(tester);
      final finger = await tester.startGesture(
        rect.centerLeft + const Offset(4, 0),
      );
      await finger.moveTo(rect.center);
      const frame = Duration(milliseconds: 16);
      final grows = _android.rows.audio.seekLine!.thumbGrows;
      for (var at = Duration.zero; at < grows + frame * 2; at += frame) {
        await finger.moveBy(const Offset(1, 0));
        await tester.pump(frame);
      }
      expect(tester.hasRunningAnimations, isFalse);
      await finger.up();
      await rest(tester);
    });

    testWidgets("web: a mouse's press holds it", (tester) async {
      await show(
        tester,
        _web,
        item: song(),
        selection: const ChatSelectionPolicy.desktop(),
      );
      await play(tester);
      await tester.pump(const Duration(seconds: 1));
      final mouse = await tester.startGesture(
        line(tester).center,
        kind: PointerDeviceKind.mouse,
      );
      expect(sent(), ['beginScrub!', ('seek', 0.5)]);
      await mouse.up();
      expect(sent(), ['endScrub']);
      await rest(tester);
    });
  });

  testWidgets("a host's seek: a claim from the slop for a mouse, a player "
      'that is told at most so often', (tester) async {
    final voice = _android.rows.voice;
    await show(
      tester,
      _android.copyWith(
        rows: _android.rows.copyWith(
          voice: voice.copyWith(
            seek: voice.seek.copyWith(
              grip: MediaSeekGrip.pointer,
              replaceSlop: true,
              live: true,
              interval: const Duration(milliseconds: 100),
              movesClock: true,
            ),
          ),
        ),
      ),
      selection: const ChatSelectionPolicy.desktop(),
    );
    await play(tester);
    final mouse = await tester.startGesture(
      at(tester, 0.2),
      kind: PointerDeviceKind.mouse,
    );
    expect(sent(), isEmpty);
    await mouse.moveTo(at(tester, 0.4));
    await mouse.moveTo(at(tester, 0.5));
    chat.later(const Duration(milliseconds: 120));
    await mouse.moveTo(at(tester, 0.6));
    await mouse.moveTo(at(tester, 0.7));
    await tester.pump();
    expect(find.text('00:14'), findsOneWidget);
    await mouse.up();
    expect(sent(), [
      'beginScrub',
      ('seek', 0.4),
      ('seek', 0.6),
      ('seek', 0.7),
      'endScrub',
    ]);
    await rest(tester);
  });
}
