/// A sent recording flies into its row by where the chat is: at its end, a
/// little above it, far above it.
///
/// **Seam:** `ChatScreen` over the composed dependencies with a fake recorder:
/// the button is held and let go, the outbox makes the row, the list goes to
/// its end, and the flight is read frame by frame.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show RecordPhase$Idle, SoundPlatform;

import '../../../support/sound_screen_rig.dart';

/// One frame after the send.
typedef _Shot = ({
  int at,
  RecordFlight flight,
  Offset? circle,
  Rect? row,
  double? old,
});

/// The chat after a recording was let go, a frame each 10 ms.
final class _Tape {
  _Tape(this.shots, this.rest);

  final List<_Shot> shots;

  /// The new row at rest.
  final Rect rest;

  List<_Shot> get flown => [
    for (final shot in shots)
      if (shot.flight == RecordFlight.flying) shot,
  ];

  /// When the new row was where it stays.
  int get arrived => shots
      .firstWhere(
        (shot) => switch (shot.row) {
          final row? => (row.top - rest.top).abs() < 0.5,
          null => false,
        },
      )
      .at;

  /// Records, held, for three seconds.
  static Future<({TestGesture press, Finder button})> hold(
    SoundScreenRig rig, {
    bool isRound = false,
  }) async {
    final tester = rig.tester;
    final button = find
        .byKey(const ValueKey<String>(ChatComposerActions.primary))
        .last;
    if (isRound) {
      await tester.tap(button);
      await rig.settle();
      // A press right after another one is left out, by the wall clock.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 450)),
      );
    }
    final press = await tester.startGesture(tester.getCenter(button));
    // It is held by the wall clock too.
    for (
      var i = 0;
      i < 20 && rig.session.phase.value is RecordPhase$Idle;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await rig.settle(1);
    }
    rig.session.record(const Duration(seconds: 3));
    await rig.settle(10);
    return (press: press, button: button);
  }

  static Future<_Tape> send(SoundScreenRig rig, {bool isRound = false}) async {
    final tester = rig.tester;
    final (:press, :button) = await hold(rig, isRound: isRound);
    final slot = ChatRecordScope.maybeOf(tester.element(button))!;
    final flight = isRound ? slot.round.flight : slot.skin.flight;
    final before = {for (final it in rig.own) it.messageId};
    final last = rig.row(59);
    await press.up();
    Finder? fresh;
    final shots = <_Shot>[];
    for (var at = 0; at < 700; at += 10) {
      await tester.pump(const Duration(milliseconds: 10));
      for (final it in rig.own) {
        if (!before.contains(it.messageId)) fresh = rig.row(it.messageId!);
      }
      Rect? rectOf(Finder? row) =>
          row == null || row.evaluate().isEmpty ? null : tester.getRect(row);
      shots.add((
        at: at,
        flight: flight.value,
        circle: slot.skin.arriving?.rect.center,
        row: rectOf(fresh),
        old: rectOf(last)?.top,
      ));
    }
    await rig.settle(30);
    return _Tape(shots, tester.getRect(fresh!));
  }
}

/// The colours of the screen.
final class _Screen {
  _Screen(this._bytes, this._width);

  final ByteData _bytes;
  final int _width;

  static Future<_Screen> of(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        final view = tester.binding.renderViews.single;
        final image = await (view.debugLayer! as OffsetLayer).toImage(
          Offset.zero & view.size,
        );
        final bytes = await image.toByteData();
        final width = image.width;
        image.dispose();
        return _Screen(bytes!, width);
      }))!;

  Color at(Offset place) {
    final at = (place.dy.round() * _width + place.dx.round()) * 4;
    return Color.fromARGB(
      255,
      _bytes.getUint8(at),
      _bytes.getUint8(at + 1),
      _bytes.getUint8(at + 2),
    );
  }

  /// How far the colour at [place] is from [color], of 255.
  double off(Offset place, Color color) {
    final it = at(place);
    double apart(double a, double b) => (a - b).abs() * 255;
    return apart(it.r, color.r) + apart(it.g, color.g) + apart(it.b, color.b);
  }
}

/// A picture of one [color], encoded.
Future<Uint8List> _pictureOf(WidgetTester tester, Color color) async =>
    (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawPaint(Paint()..color = color);
      final image = await recorder.endRecording().toImage(64, 64);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return bytes!.buffer.asUint8List();
    }))!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A phone's window.
  void asPhone(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  ChatScrollController scrollOf(WidgetTester tester) =>
      tester.widget<ChatScrollView>(find.byType(ChatScrollView)).controller;

  // Brings the chat [pixels] up from its end.
  Future<void> up(SoundScreenRig rig, double pixels) async {
    scrollOf(rig.tester).scrollBy(pixels);
    await rig.settle();
  }

  // Brings the chat to where its end is not built.
  Future<void> farUp(SoundScreenRig rig) async {
    scrollOf(rig.tester).jumpTo(10);
    await rig.settle();
    expect(rig.row(59), findsNothing);
  }

  void expectInPlace(_Tape tape) {
    for (final shot in tape.shots.skipWhile((it) => it.at < 320)) {
      expect(shot.row, isNotNull, reason: 'at ${shot.at}');
      expect(shot.row!.top, closeTo(tape.rest.top, 0.5));
    }
  }

  group('Android', () {
    final android = TargetPlatformVariant.only(TargetPlatform.android);

    testWidgets(
      'at the end a voice flies along with the row that comes up',
      (tester) async {
        asPhone(tester);
        final rig = await SoundScreenRig.pump(tester);
        final tape = await _Tape.send(rig);
        expect(tape.flown, isNotEmpty);
        expect(tape.flown.last.at - tape.flown.first.at, closeTo(220, 20));
        expectInPlace(tape);
        await rig.leave();
      },
      variant: android,
    );

    testWidgets('a little above the end the list is there as soon, and the '
        'voice lands on the row', (tester) async {
      asPhone(tester);
      final rig = await SoundScreenRig.pump(tester);
      await up(rig, 60);
      final tape = await _Tape.send(rig);
      expect(tape.flown, isNotEmpty);
      expectInPlace(tape);
      // The list goes to its end without a jump.
      final tops = [for (final shot in tape.shots) ?shot.old];
      for (final (index, top) in tops.indexed.skip(1)) {
        expect(tops[index - 1] - top, inInclusiveRange(-0.5, 40));
      }
      final end = tape.flown.last;
      final row = end.row!;
      expect(end.circle!.dy, inInclusiveRange(row.top, row.bottom));
      await rig.leave();
    }, variant: android);

    testWidgets('a row that has more than three of its heights to come is not '
        'flown to: the circle goes at once', (tester) async {
      asPhone(tester);
      final rig = await SoundScreenRig.pump(tester);
      await up(rig, 320);
      final tape = await _Tape.send(rig);
      expect(tape.flown, isEmpty);
      expect(
        tape.shots.where((it) => it.flight == RecordFlight.waiting).length,
        lessThan(6),
      );
      expectInPlace(tape);
      await rig.leave();
    }, variant: android);

    testWidgets('far above the end no voice flies, and the list is at its end '
        'as soon', (tester) async {
      asPhone(tester);
      final rig = await SoundScreenRig.pump(tester);
      await farUp(rig);
      final tape = await _Tape.send(rig);
      expect(tape.flown, isEmpty);
      expectInPlace(tape);
      await rig.leave();
    }, variant: android);

    testWidgets('a round video has its picture in the air and in its row', (
      tester,
    ) async {
      const color = Color(0xFF20C040);
      asPhone(tester);
      final rig = await SoundScreenRig.pump(tester);
      rig.session.cover = await _pictureOf(tester, color);
      final (:press, :button) = await _Tape.hold(rig, isRound: true);
      final round = ChatRecordScope.maybeOf(tester.element(button))!.round;
      final before = {for (final it in rig.own) it.messageId};
      await press.up();
      // The file is looked at and the picture read by the wall clock.
      for (
        var i = 0;
        i < 40 && round.flight.value != RecordFlight.flying;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 5));
      }
      expect(round.flight.value, RecordFlight.flying);

      // Off the middle, where a control may be.
      Offset inside(Rect circle) =>
          circle.center - Offset(circle.width / 4, circle.width / 4);
      var last = 1000.0;
      final seen = <RecordFlight>{};
      for (var at = 0; at < 600; at += 10) {
        final flight = round.flight.value;
        seen.add(flight);
        final screen = await _Screen.of(tester);
        final fresh = rig.own.firstWhere(
          (it) => !before.contains(it.messageId),
        );
        final cell = find.descendant(
          of: rig.row(fresh.messageId!),
          matching: find.byType(ChatRecordLanding),
        );
        final circle = flight == RecordFlight.none
            ? tester.getRect(cell)
            : round.frame.picture;
        final off = screen.off(inside(circle), color);
        final reason = 'at $at, $flight';
        // It comes over the camera's and stays.
        expect(off, lessThanOrEqualTo(last + 6), reason: reason);
        if (at >= 260) expect(off, lessThan(12), reason: reason);
        // A circle: nothing of it in the corner of its square.
        if (at >= 260) {
          expect(
            screen.off(circle.topLeft + const Offset(4, 4), color),
            greaterThan(60),
            reason: reason,
          );
        }
        last = off;
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(seen, {
        RecordFlight.flying,
        RecordFlight.landed,
        RecordFlight.none,
      });
      await rig.leave();
    }, variant: android);

    testWidgets('a round video flies from however far', (tester) async {
      asPhone(tester);
      final rig = await SoundScreenRig.pump(tester);
      await farUp(rig);
      final tape = await _Tape.send(rig, isRound: true);
      expect(tape.flown, isNotEmpty);
      expectInPlace(tape);
      await rig.leave();
    }, variant: android);
  });

  group('iOS', () {
    final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

    for (final isRound in [false, true]) {
      final what = isRound ? 'round video' : 'voice';

      testWidgets('a $what flies at the end', (tester) async {
        asPhone(tester);
        final rig = await SoundScreenRig.pump(
          tester,
          platform: SoundPlatform.ios,
        );
        final tape = await _Tape.send(rig, isRound: isRound);
        expect(tape.flown, isNotEmpty);
        await rig.leave();
      }, variant: ios);

      testWidgets('a $what does not fly above it, however little', (
        tester,
      ) async {
        asPhone(tester);
        final rig = await SoundScreenRig.pump(
          tester,
          platform: SoundPlatform.ios,
        );
        await up(rig, 60);
        final tape = await _Tape.send(rig, isRound: isRound);
        expect(tape.flown, isEmpty);
        expectInPlace(tape);
        await rig.leave();
      }, variant: ios);
    }
  });
}
