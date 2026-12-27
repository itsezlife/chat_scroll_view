/// A sent voice message's circle on its way into its row.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatScrollController;
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_skin_rig.dart';

/// The chat over the composer: the rows of the takes that were sent, each a
/// control of 48 that asks for its send origin as a row of the outbox does.
class FakeChat {
  FakeChat({this.away = 0});

  /// How many heights of a row the rows are below their places.
  final double away;
  late final ValueNotifier<double> slide = ValueNotifier(away * 48);
  final ChatScrollController scroll = ChatScrollController();
  final ValueNotifier<List<MediaItemId>> rows = ValueNotifier(const []);
  final ValueNotifier<double> bottom = ValueNotifier(100);
  final Map<MediaItemId, Rect> origins = {};
  final List<RecordFlight> stages = [];
  late final MessageMediaState state = MessageMediaState(
    sendOrigin: origins.remove,
  );

  /// Whether the row comes with the take, as an outbox's does.
  bool shows = true;

  Future<bool> take(ChatRecordSkin skin) async {
    final id = MediaItemId('v${rows.value.length}');
    if (skin.startFlight() case final origin?) origins[id] = origin;
    if (shows) rows.value = [...rows.value, id];
    return true;
  }

  Widget build(ChatRecordSkin skin) => MessageMediaStateScope(
    state: state,
    child: SendFlightScope(
      scroll: scroll,
      rowSlide: slide,
      policy: const SendFlightPolicy.android(),
      child: _rows(skin),
    ),
  );

  Widget _rows(ChatRecordSkin skin) => ListenableBuilder(
    listenable: Listenable.merge([rows, bottom]),
    builder: (context, _) => Stack(
      children: [
        for (final (index, id) in rows.value.indexed)
          Positioned(
            left: 40,
            bottom: bottom.value + 60.0 * (rows.value.length - 1 - index),
            width: 48,
            height: 48,
            child: ChatRecordLanding(
              key: ValueKey(id),
              flyer: skin,
              kind: SendFlightKind.voice,
              itemId: id,
              color: const Color(0xFF00FF00),
              child: const ColoredBox(
                key: ValueKey('control'),
                color: Color(0xFF00FF00),
              ),
            ),
          ),
      ],
    ),
  );
}

/// What is on the screen, a colour at a time.
class _Pixels {
  _Pixels(this._bytes, this._width);

  final ByteData _bytes;
  final int _width;

  static Future<_Pixels> of(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        final view = tester.binding.renderViews.single;
        final image = await (view.debugLayer! as OffsetLayer).toImage(
          Offset.zero & view.size,
        );
        final bytes = await image.toByteData();
        final width = image.width;
        image.dispose();
        return _Pixels(bytes!, width);
      }))!;

  Color at(Offset place) {
    final at = (place.dy.round() * _width + place.dx.round()) * 4;
    return Color.fromARGB(
      _bytes.getUint8(at + 3),
      _bytes.getUint8(at),
      _bytes.getUint8(at + 1),
      _bytes.getUint8(at + 2),
    );
  }
}

extension on BuildContext {
  Color get chromeButton => ChromeThemeScope.recordOf(this).button;
}

void main() {
  Duration ms(int value) => Duration(milliseconds: value);

  Future<SkinRig> pump(
    WidgetTester tester,
    FakeChat chat, {
    ChatRecordStyle style = ChatRecordStyle.android,
    ChatRecordPartBuilder? flightBuilder,
    TextDirection direction = TextDirection.ltr,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
  }) async {
    final rig = await SkinRig.pump(
      tester,
      style: style,
      chat: chat.build,
      onTake: chat.take,
      flightBuilder: flightBuilder,
      direction: direction,
      speed: speed,
    );
    rig.skin.flight.addListener(() => chat.stages.add(rig.skin.flight.value));
    return rig;
  }

  // Sends the locked recording. The row is there with the next frame.
  Future<void> send(SkinRig rig) async {
    rig.session.send();
    await rig.tester.pump();
    await rig.tester.pump();
  }

  // Whether the row shows its own control in its place, not along the flight.
  bool showsControl(WidgetTester tester, MediaItemId id) {
    Finder inRow(Type type) => find.descendant(
      of: find.byKey(ValueKey(id)),
      matching: find.byType(type),
    );
    return inRow(Opacity).evaluate().isEmpty &&
        tester
            .widgetList<Visibility>(inRow(Visibility))
            .every((widget) => widget.visible);
  }

  testWidgets('it flies into the row and hands over without a jump', (
    tester,
  ) async {
    final chat = FakeChat();
    final rig = await pump(tester, chat);
    await rig.lock();
    final middle = rig.middle;
    await send(rig);
    const id = MediaItemId('v0');
    expect(rig.skin.flight.value, RecordFlight.flying);
    expect(showsControl(tester, id), isFalse);
    expect(rig.skin.flightFrame!.radius, closeTo(41, 0.5));
    final row = tester.getRect(find.byKey(const ValueKey(id)));

    // Frame by frame to the last one it is drawn in.
    RecordFlightFrame? last;
    Rect? arriving;
    for (var at = 0; at < 260; at += 2) {
      if (rig.skin.flightFrame case final frame?) {
        last = frame;
        arriving = rig.skin.arriving!.rect;
        expect(showsControl(tester, id), isFalse);
      } else {
        break;
      }
      await tester.pump(ms(2));
    }
    // The handover: the control stands where the circle was, as large, and
    // from this very frame on.
    expect(last!.radius, closeTo(24, 0.05));
    expect(last.arrived, closeTo(1, 0.005));
    expect((middle + last.centre - row.center).distance, lessThan(0.5));
    expect((arriving!.center - row.center).distance, lessThan(0.5));
    expect(rig.skin.flight.value, RecordFlight.none);
    expect(showsControl(tester, id), isTrue);
    expect(chat.stages, [
      RecordFlight.waiting,
      RecordFlight.flying,
      RecordFlight.none,
    ]);
    await rig.run(ms(600));
    expect(rig.skin.moment.isShown, isFalse);
    expect(find.byKey(SkinRig.field), findsOneWidget);
  });

  testWidgets('a row nothing flies to is only its control', (tester) async {
    final chat = FakeChat();
    final rig = await pump(tester, chat);
    chat.rows.value = const [MediaItemId('v0')];
    await tester.pump();
    expect(find.byKey(const ValueKey('control')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ChatRecordLanding),
        matching: find.byType(Visibility),
      ),
      findsNothing,
    );
    expect(rig.skin.flight.value, RecordFlight.none);
  });

  testWidgets('a host that asks a moment after the send still has it fly, '
      'one that asks too late does not', (tester) async {
    final rig = await SkinRig.pump(tester);
    await rig.lock();
    await send(rig);
    expect(rig.skin.moment.leaving, RecordLeaving.sent);
    await tester.pump(ms(50));
    expect(rig.skin.startFlight(), isNotNull);
    expect(rig.skin.flight.value, RecordFlight.waiting);
    expect(rig.skin.startFlight(), isNull);
    rig.skin.land(() => const Rect.fromLTWH(40, 500, 48, 48));
    expect(rig.skin.flight.value, RecordFlight.flying);
    await rig.run(ms(700));
    expect(rig.skin.moment.isShown, isFalse);

    final late = await SkinRig.pump(tester);
    await late.lock();
    await send(late);
    await tester.pump(ms(250));
    expect(late.skin.startFlight(), isNull);
    expect(late.skin.flight.value, RecordFlight.none);
    await late.run(ms(700));
  });

  testWidgets('it follows the row as the row moves', (tester) async {
    final chat = FakeChat();
    final rig = await pump(tester, chat);
    await rig.lock();
    await send(rig);
    await tester.pump(ms(100));
    chat.bottom.value = 200;
    await tester.pump(ms(60));
    await tester.pump(ms(58));
    final row = tester.getRect(find.byKey(const ValueKey(MediaItemId('v0'))));
    expect(
      (rig.middle + rig.skin.flightFrame!.centre - row.center).distance,
      lessThan(1),
    );
    await rig.run(ms(700));
  });

  testWidgets('a row that is off screen is not waited for longer than its '
      'time: the circle goes by itself', (tester) async {
    final chat = FakeChat()..shows = false;
    final rig = await pump(tester, chat);
    await rig.lock();
    await send(rig);
    expect(rig.skin.flight.value, RecordFlight.waiting);
    expect(rig.skin.moment.leaving, isNull);
    await tester.pump(ms(190));
    expect(rig.skin.flight.value, RecordFlight.waiting);
    await tester.pump(ms(20));
    expect(rig.skin.flight.value, RecordFlight.none);
    expect(rig.skin.moment.leaving, RecordLeaving.sent);
    expect(rig.skin.flightFrame, isNull);
    // Its row comes too late, and simply shows itself.
    chat.rows.value = const [MediaItemId('v0')];
    await tester.pump();
    await tester.pump();
    expect(showsControl(tester, const MediaItemId('v0')), isTrue);
    expect(rig.skin.flight.value, RecordFlight.none);
    await rig.run(ms(700));
    expect(rig.skin.moment.isShown, isFalse);
  });

  testWidgets('a list that is not at its end brings the row from too far: it '
      'shows itself, and the circle goes at once', (tester) async {
    final chat = FakeChat(away: 3);
    final rig = await pump(tester, chat);
    await rig.lock();
    await send(rig);
    await tester.pump();
    expect(rig.skin.flight.value, RecordFlight.none);
    expect(rig.skin.moment.leaving, RecordLeaving.sent);
    expect(showsControl(tester, const MediaItemId('v0')), isTrue);
    // From the start on, in the time a flight takes.
    await rig.run(ms(110));
    final half = RecordCircleFrame.at(rig.skin.moment, rig.skin.style);
    expect(half.alpha, closeTo(0.5, 0.1));
    await rig.run(ms(120));
    expect(RecordCircleFrame.at(rig.skin.moment, rig.skin.style).alpha, 0);
    await rig.run(ms(700));
    // A little nearer it would have flown.
    final near = FakeChat(away: 2.9);
    final other = await pump(tester, near);
    await other.lock();
    await send(other);
    expect(other.skin.flight.value, RecordFlight.flying);
    await other.run(ms(700));
  });

  testWidgets('a second row that comes while one flies shows itself, and the '
      'first flight ends as it began', (tester) async {
    final chat = FakeChat();
    final rig = await pump(tester, chat);
    await rig.lock();
    await send(rig);
    await tester.pump(ms(50));
    chat.origins[const MediaItemId('v1')] = const Rect.fromLTWH(0, 0, 9, 9);
    chat.rows.value = [...chat.rows.value, const MediaItemId('v1')];
    await tester.pump();
    await tester.pump();
    expect(showsControl(tester, const MediaItemId('v1')), isTrue);
    expect(showsControl(tester, const MediaItemId('v0')), isFalse);
    expect(rig.skin.flight.value, RecordFlight.flying);
    await rig.run(ms(700));
    expect(showsControl(tester, const MediaItemId('v0')), isTrue);
  });

  testWidgets('a new recording ends the flight of the last one', (
    tester,
  ) async {
    final chat = FakeChat();
    final rig = await pump(tester, chat);
    await rig.lock();
    await send(rig);
    await tester.pump(ms(50));
    rig.record.activate();
    await tester.pump();
    await tester.pump();
    expect(rig.record.value.isRecording, isTrue);
    expect(rig.skin.flight.value, RecordFlight.none);
    expect(rig.skin.flightFrame, isNull);
    expect(showsControl(tester, const MediaItemId('v0')), isTrue);
    rig.stop();
  });

  testWidgets('nobody took it: it waits in its preview, and nothing flies', (
    tester,
  ) async {
    final taken = Completer<bool>();
    Rect? origin;
    final rig = await SkinRig.pump(
      tester,
      onTake: (skin) {
        origin = skin.startFlight();
        return taken.future;
      },
    );
    await rig.lock();
    await send(rig);
    expect(origin?.center, rig.middle);
    expect(rig.skin.flight.value, RecordFlight.waiting);
    taken.complete(false);
    await tester.pump();
    await tester.pump();
    expect(rig.record.value.phase, isA<RecordPhase$Preview>());
    expect(rig.skin.flight.value, RecordFlight.none);
    expect(rig.skin.panel.value, ChatRecordPanel.preview);
    await rig.run(ms(900));
  });

  testWidgets('sent from the preview there is no circle to fly', (
    tester,
  ) async {
    Rect? origin = Rect.zero;
    final rig = await SkinRig.pump(
      tester,
      onTake: (skin) async {
        origin = skin.startFlight();
        return true;
      },
    );
    await rig.preview();
    await tester.tapAt(rig.middle);
    await tester.pump();
    await tester.pump();
    expect(rig.sent, ['chat']);
    expect(origin, isNull);
    expect(rig.skin.flight.value, RecordFlight.none);
    await rig.run(ms(900));
  });

  testWidgets('it starts at the button where the text runs from the right', (
    tester,
  ) async {
    final chat = FakeChat();
    final rig = await pump(tester, chat, direction: TextDirection.rtl);
    await rig.lock();
    await send(rig);
    expect(rig.middle.dx, lessThan(50));
    expect(rig.skin.flightFrame!.centre.distance, lessThan(8));
    await rig.run(ms(700));
    expect(showsControl(tester, const MediaItemId('v0')), isTrue);
  });

  testWidgets('let go a little aside it starts there, on either side', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      final rig = await SkinRig.pump(tester, direction: direction);
      final press = await rig.hold();
      final aside = direction == TextDirection.ltr ? -40.0 : 40.0;
      await rig.slide(press, Offset(aside, 0));
      final origin = rig.skin.startFlight()!;
      final way = origin.center - rig.middle;
      expect(way.dx.sign, aside.sign, reason: '$direction');
      expect(way.dx.abs(), greaterThan(5), reason: '$direction');
      await press.up();
      await rig.run(ms(900));
    }
  });

  testWidgets('one circle is drawn, never the one it left', (tester) async {
    final chat = FakeChat();
    final rig = await pump(tester, chat);
    await rig.lock();
    await send(rig);
    await tester.pump(ms(60));
    final pixels = await _Pixels.of(tester);
    final button = tester.element(find.byType(ChatRecordButton)).chromeButton;
    final centre = rig.middle + rig.skin.flightFrame!.centre;
    // Beside the glyphs, inside the circle: between the two colours.
    final flown = pixels.at(centre + const Offset(0, 24));
    expect(flown.g, greaterThan(button.g));
    expect(flown.g, lessThan(1));
    // Where the circle was, there is the bare page again.
    expect(
      pixels.at(rig.middle + const Offset(0, -30)),
      isSameColorAs(pixels.at(const Offset(5, 5))),
    );
    await rig.run(ms(700));
  });

  testWidgets('without motion the row is simply there', (tester) async {
    final chat = FakeChat();
    final rig = await pump(tester, chat, speed: ChromeMotionSpeed.instant);
    await rig.lock();
    await send(rig);
    expect(chat.stages, isEmpty);
    expect(showsControl(tester, const MediaItemId('v0')), isTrue);
  });

  group('a host', () {
    testWidgets('swaps the motion', (tester) async {
      final chat = FakeChat();
      final rig = await pump(
        tester,
        chat,
        style: ChatRecordStyle.android.copyWith(
          flight: const RecordFlightSpec(
            path: MediaSendFlightPolicy(
              duration: Duration(milliseconds: 1000),
              horizontalCurve: Curves.linear,
              verticalCurve: Curves.linear,
            ),
          ),
        ),
      );
      await rig.lock();
      await send(rig);
      await tester.pump(ms(500));
      expect(rig.skin.flightFrame!.radius, closeTo((41 + 24) / 2, 0.6));
      await rig.run(ms(1100));
      expect(showsControl(tester, const MediaItemId('v0')), isTrue);
      expect(rig.skin.moment.isShown, isFalse);
    });

    testWidgets('swaps what is drawn', (tester) async {
      final chat = FakeChat();
      final rig = await pump(
        tester,
        chat,
        flightBuilder: (context, skin) => ListenableBuilder(
          listenable: skin,
          builder: (context, _) =>
              Text(skin.flightFrame == null ? 'still' : 'flies'),
        ),
      );
      await rig.lock();
      expect(find.text('still'), findsOneWidget);
      await send(rig);
      expect(find.text('flies'), findsOneWidget);
      await rig.run(ms(700));
    });

    testWidgets('switches it off: the circle grows and fades', (tester) async {
      final chat = FakeChat();
      final rig = await pump(
        tester,
        chat,
        style: ChatRecordStyle.android.copyWith(withoutFlight: true),
      );
      await rig.lock();
      await send(rig);
      expect(chat.stages, isEmpty);
      expect(chat.origins, isEmpty);
      expect(rig.skin.moment.leaving, RecordLeaving.sent);
      expect(showsControl(tester, const MediaItemId('v0')), isTrue);
      await tester.pump(ms(150));
      final circle = RecordCircleFrame.at(rig.skin.moment, rig.skin.style);
      expect(circle.radius, greaterThan(41));
      await rig.run(ms(700));
    });
  });
}
