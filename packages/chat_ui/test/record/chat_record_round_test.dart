/// The picture a round video is recorded in: when it comes, what it shows and
/// how it goes.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_rig.dart' show ToldRecordSession;
import 'chat_record_round_rig.dart';

void main() {
  group('it comes', () {
    testWidgets('with a round video, and never with a voice', (tester) async {
      final rig = await RoundRig.pump(tester);
      expect(rig.round.moment.isShown, isFalse);
      expect(find.byType(Texture), findsNothing);
      await rig.hold();
      expect(rig.round.moment.isShown, isTrue);

      final voice = await RoundRig.pump(tester, kind: RecordKind.voice);
      await voice.hold();
      expect(voice.record.value.isRecording, isTrue);
      expect(voice.round.moment.isShown, isFalse);
    });

    testWidgets('while the camera still opens, where the look says so', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      rig.session.holdsStart = true;
      await rig.hold();
      expect(rig.record.value.phase, isA<RecordPhase$Starting>());
      expect(rig.round.moment.isShown, isTrue);
      expect(rig.frame.cover, 1);

      final web = await RoundRig.pump(tester, style: ChatRecordStyle.web);
      web.session.holdsStart = true;
      web.record.activate();
      await tester.pump();
      expect(web.record.value.phase, isA<RecordPhase$Starting>());
      expect(web.round.moment.isShown, isFalse);
    });

    testWidgets('TB-10 TB-11 TB-12 but not before the access is there', (
      tester,
    ) async {
      for (final style in [ChatRecordStyle.android, ChatRecordStyle.ios]) {
        final rig = await RoundRig.pump(tester, style: style);
        final rules = Completer<bool>();
        rig.session
          ..rules = RecordRules(mayStart: (ownerKey, kind) => rules.future)
          ..asksNext = true
          ..holdsStart = true;
        await rig.hold();
        RecordStartStep step() =>
            (rig.record.value.phase as RecordPhase$Starting).step;
        await rig.run(200);
        expect(step(), RecordStartStep.checking);
        expect(rig.round.moment.isShown, isFalse);
        rules.complete(true);
        await rig.run(200);
        expect(step(), RecordStartStep.asking);
        expect(rig.round.moment.isShown, isFalse);
        rig.session.answer(allowed: true);
        await tester.pump();
        expect(step(), RecordStartStep.opening);
        expect(rig.round.moment.isShown, isTrue);
      }
    });

    testWidgets('and goes again when it is refused', (tester) async {
      final rig = await RoundRig.pump(tester);
      rig.session
        ..holdsStart = true
        ..refuseNext = const RecordRefusal.permission();
      await rig.hold();
      rig.session.open();
      await tester.pump();
      await tester.pump();
      expect(rig.round.moment.leaving, RecordLeaving.cancelled);
      await rig.run(700);
      expect(rig.round.moment.isShown, isFalse);
    });

    testWidgets('into its place, and stands still there', (tester) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      expect(rig.frame.picture.width, 356);
      expect(rig.frame.picture.center, const Offset(192, 319));
      expect(rig.frame.veil, 1);
      expect(rig.round.isMoving, isFalse);
      final circle = tester.getRect(find.byKey(ChatRecordRound.pictureKey));
      expect(circle.center, const Offset(192, 319));
      expect(circle.width, 356);
    });

    testWidgets('at once without motion', (tester) async {
      final rig = await RoundRig.pump(tester, speed: ChromeMotionSpeed.instant);
      rig.record.activate();
      await tester.pump();
      await tester.pump();
      expect(rig.frame.alpha, 1);
      expect(rig.frame.picture.width, 356);
      rig.session.send();
      await tester.pump();
      await tester.pump();
      expect(rig.round.moment.isShown, isFalse);
      expect(rig.round.flight.value, RecordFlight.none);
    });
  });

  testWidgets('TB-13 TB-14 TB-16 TB-17 by what a session tells, and when', (
    tester,
  ) async {
    final session = ToldRecordSession();
    final record = ChatRecordController(
      session: session,
      desk: ChatRecordDesk(onTake: (ownerKey, take) async => true),
      ownerKey: 'chat',
      policy: ChatRecordPolicy.android,
      confirm: (question) async => true,
    );
    final skin = ChatRecordSkin(record: record, vsync: const TestVSync());
    final round = ChatRecordRoundSkin(skin: skin, vsync: const TestVSync());
    addTearDown(() {
      round.dispose();
      skin.dispose();
      record.dispose();
    });
    const camera = RecordCamera(canSwitch: true);
    const checking = RecordPhase$Starting(
      ownerKey: 'chat',
      kind: RecordKind.round,
    );
    const idle = RecordPhase.idle(kind: RecordKind.round);
    void isShown({required bool shown}) {
      expect(skin.moment.isShown, shown);
      expect(round.moment.isShown, shown);
    }

    // It ends with nothing shown: nothing leaves.
    session.phase.value = checking;
    session.phase.value = checking.copyWith(step: RecordStartStep.asking);
    session.phase.value = idle;
    isShown(shown: false);
    expect(skin.dust, isNull);
    expect(skin.panel.value, ChatRecordPanel.none);

    // It never says how far it is: shown once it records.
    session.phase.value = checking;
    session.phase.value = checking.copyWith(camera: camera);
    isShown(shown: false);
    session.phase.value = const RecordPhase.recordingHeld(
      LiveRecording(ownerKey: 'chat', kind: RecordKind.round, camera: camera),
    );
    isShown(shown: true);
    expect(round.hasCamera, isTrue);
    skin.speed = ChromeMotionSpeed.instant;
    session.phase.value = idle;
    isShown(shown: false);

    // The camera is told after the opening.
    final opening = checking.copyWith(step: RecordStartStep.opening);
    session.phase.value = opening;
    isShown(shown: true);
    expect(round.hasCamera, isFalse);
    session.phase.value = opening.copyWith(camera: camera);
    expect(round.hasCamera, isTrue);
    expect(round.camera, camera);
  });

  group('the picture', () {
    testWidgets('is the centre square of the frames, upright and mirrored', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      final texture = find.byType(Texture);
      expect(tester.widget<Texture>(texture).textureId, 7);
      final box = tester.renderObject<RenderBox>(texture);
      expect(box.size, const Size(640, 480));
      // The frames lie on their side: after the turn their long side stands,
      // and the short one fills the circle.
      Offset seen(Offset frame) => box.localToGlobal(frame);
      const middle = Offset(320, 240);
      expect(seen(middle).dx, closeTo(192, 1e-6));
      expect(seen(middle).dy, closeTo(319, 1e-6));
      // One step down the frame is a step to the left once turned clockwise,
      // and to the right in the mirror.
      final down = seen(middle + const Offset(0, 240)) - seen(middle);
      expect(down.dx, closeTo(178, 1e-6));
      expect(down.dy, closeTo(0, 1e-6));
      final right = seen(middle + const Offset(240, 0)) - seen(middle);
      expect(right.dx, closeTo(0, 1e-6));
      expect(right.dy, closeTo(178, 1e-6));
    });

    testWidgets('is covered until it is there and whenever it stands still', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      await rig.hold();
      await tester.pump(const Duration(milliseconds: 300));
      expect(rig.frame.cover, 1);
      expect(rig.frame.sheen, isNotNull);
      expect(rig.round.isMoving, isTrue);
      rig.session.show(RoundRig.front);
      await rig.run(130);
      expect(rig.frame.cover, 0);
      rig.session.show(
        const RecordPicture(
          textureId: 7,
          size: MediaDimensions(640, 480),
          isStill: true,
        ),
      );
      await tester.pump();
      expect(rig.frame.cover, 1);
      expect(rig.frame.sheen, isNull);
    });

    group('under the cover of a change', () {
      const still = RecordPicture(
        textureId: 7,
        size: MediaDimensions(640, 480),
        quarterTurns: 1,
        isMirrored: true,
        isStill: true,
      );

      Iterable<ImageFilterLayer> filters(WidgetTester tester) =>
          tester.layers.whereType<ImageFilterLayer>();

      testWidgets('is blurred once, however long that takes, and let go '
          'after it', (tester) async {
        final frames = _Frames();
        final rig = await RoundRig.pump(
          tester,
          pictureBuilder: (_, _) => CustomPaint(painter: frames),
        );
        await rig.lock();
        final alive = <ui.Image>{};
        var made = 0;
        ui.Image.onCreate = (image) {
          alive.add(image);
          made++;
        };
        ui.Image.onDispose = alive.remove;
        addTearDown(() => ui.Image.onCreate = ui.Image.onDispose = null);

        rig.session.show(still);
        for (var i = 0; i < 20; i++) {
          await rig.run(20);
          expect(filters(tester), isEmpty);
        }
        expect(rig.frame.cover, 1);
        expect(made, 1);
        rig.session.show(RoundRig.front);
        await rig.run(60);
        expect(rig.frame.cover, inExclusiveRange(0, 1));
        expect(made, 1);
        expect(filters(tester), isEmpty);
        await rig.run(200);
        expect(rig.frame.cover, 0);
        expect(alive, isEmpty);

        // The next change has the picture of its own.
        rig.session.show(still);
        await rig.run(100);
        expect(made, 2);
      });

      testWidgets('of a texture is the frame it had', (tester) async {
        final rig = await RoundRig.pump(tester);
        await rig.lock();
        final sizes = <(int, int)>[];
        ui.Image.onCreate = (image) => sizes.add((image.width, image.height));
        addTearDown(() => ui.Image.onCreate = null);
        rig.session.show(still);
        await rig.run(300);
        rig.session.show(RoundRig.front);
        await rig.run(60);
        expect(rig.frame.cover, inExclusiveRange(0, 1));
        final (width, height) = sizes.single;
        expect(width, height);
        expect(width, lessThan(120));
        await rig.run(200);
      });

      testWidgets('of a look without a blur is the picture itself', (
        tester,
      ) async {
        final rig = await RoundRig.pump(
          tester,
          style: ChatRecordStyle.android.copyWith(
            round: ChatRecordStyle.android.round.copyWith(coverBlur: 0),
          ),
        );
        await rig.lock();
        var made = 0;
        ui.Image.onCreate = (_) => made++;
        addTearDown(() => ui.Image.onCreate = null);
        rig.session.show(still);
        await rig.run(300);
        expect(rig.frame.cover, 1);
        expect(made, 0);
      });

      testWidgets('looks as one blurred in every frame', (tester) async {
        final rig = await RoundRig.pump(
          tester,
          pixelRatio: 2,
          pictureBuilder: (_, _) => CustomPaint(painter: _Frames()),
        );
        await rig.lock();
        rig.session.show(still);
        await rig.run(700);
        final spec = rig.round.spec;
        final baked = await _stagePixels(tester);
        await tester.pumpWidget(const SizedBox());
        // The same with a blur in every frame, put in by the host's slot.
        final other = await RoundRig.pump(
          tester,
          pixelRatio: 2,
          pictureBuilder: (_, _) => ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: spec.coverBlur,
              sigmaY: spec.coverBlur,
              tileMode: TileMode.clamp,
            ),
            child: CustomPaint(painter: _Frames()),
          ),
          style: ChatRecordStyle.android.copyWith(
            round: spec.copyWith(coverBlur: 0),
          ),
        );
        await other.lock();
        other.session.show(still);
        await other.run(700);
        final live = await _stagePixels(tester);
        expect(baked.length, live.length);
        var sum = 0;
        var most = 0;
        for (var i = 0; i < live.length; i++) {
          final apart = (live[i] - baked[i]).abs();
          sum += apart;
          most = math.max(most, apart);
        }
        expect(sum / live.length, lessThan(0.25));
        expect(most, lessThan(10));
      });
    });

    testWidgets('is the take\'s in the preview, the ring left as it was', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      await rig.preview();
      expect(rig.record.value.panel, ChatRecordPanel.preview);
      expect(rig.round.moment.isShown, isTrue);
      expect(rig.round.moment.leaving, isNull);
      expect(rig.round.moment.isFinished, isTrue);
      // The camera's texture is gone with the camera.
      expect(find.byType(Texture), findsNothing);
      expect(rig.frame.sweep, closeTo(4 / 60, 0.001));
      rig.session.show(
        const RecordPicture(textureId: 9, size: MediaDimensions(480, 480)),
      );
      await rig.run(200);
      expect(tester.widget<Texture>(find.byType(Texture)).textureId, 9);
      expect(rig.frame.cover, 0);
    });
  });

  for (final (name, style, follows) in [
    ('android', ChatRecordStyle.android, false),
    ('ios', ChatRecordStyle.ios, false),
    ('desktop', ChatRecordStyle.desktop, true),
  ]) {
    testWidgets('$name: a loud round video ${follows ? 'moves' : 'leaves'} '
        'the waves of the button', (tester) async {
      final rig = await RoundRig.pump(tester, style: style);
      await rig.lock();
      for (var i = 0; i < 60; i++) {
        rig.session.record(const Duration(milliseconds: 16), level: 1);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(rig.skin.moment.level, follows ? greaterThan(.5) : 0);
      for (final wave in rig.skin.waves) {
        expect(
          wave.scale,
          follows
              ? greaterThan(wave.spec.restScale + .1)
              : closeTo(wave.spec.restScale, 1e-6),
        );
      }
    });
  }

  testWidgets('at its longest the ring is full, and the take waits', (
    tester,
  ) async {
    final rig = await RoundRig.pump(tester);
    await rig.lock();
    rig.session.record(const Duration(seconds: 58), level: 0);
    await tester.pump();
    expect(rig.frame.sweep, closeTo(1, 0.001));
    rig.session.stopToPreview();
    await tester.pump();
    await tester.pump();
    expect(rig.record.value.panel, ChatRecordPanel.preview);
    expect(rig.frame.sweep, closeTo(1, 0.001));
    expect(rig.round.flight.value, RecordFlight.none);
  });

  testWidgets('the ring fills by the session\'s longest, and of any length '
      'stays empty', (tester) async {
    final rig = await RoundRig.pump(
      tester,
      longest: const Duration(seconds: 30),
    );
    await rig.lock();
    rig.session.record(const Duration(seconds: 13), level: 0);
    await tester.pump();
    expect(rig.frame.sweep, closeTo(0.5, 0.001));

    final free = await RoundRig.pump(tester, longest: null);
    await free.lock();
    expect(free.frame.sweep, 0);
  });

  group('it goes', () {
    testWidgets('down to the bin when it is cancelled', (tester) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      rig.skin.cancel();
      await tester.pump();
      expect(rig.round.moment.leaving, RecordLeaving.cancelled);
      expect(rig.round.flight.value, RecordFlight.none);
      await rig.run(100);
      expect(rig.frame.picture.center.dx, lessThan(120));
      await rig.run(600);
      expect(rig.round.moment.isShown, isFalse);
      expect(rig.round.isMoving, isFalse);
    });

    testWidgets('into the row it is sent as', (tester) async {
      const row = Rect.fromLTWH(156, 380, 220, 220);
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      final stages = <RecordFlight>[];
      rig.round.flight.addListener(() => stages.add(rig.round.flight.value));
      rig.session.send();
      await tester.pump();
      await rig.run(200);
      expect(rig.round.flight.value, RecordFlight.waiting);
      expect(rig.frame.picture.width, 356);
      rig.round.land(() => row);
      await rig.run(150);
      expect(rig.round.flight.value, RecordFlight.flying);
      expect(rig.frame.picture.width, inExclusiveRange(220, 356));
      await rig.run(160);
      expect(rig.round.flight.value, RecordFlight.landed);
      expect(rig.frame.picture.top, closeTo(380, 0.01));
      await rig.run(400);
      expect(rig.round.moment.isShown, isFalse);
      expect(stages, [
        RecordFlight.waiting,
        RecordFlight.flying,
        RecordFlight.landed,
        RecordFlight.none,
      ]);
    });

    testWidgets('from the preview with its first picture behind the player\'s, '
        'which is gone as it is sent', (tester) async {
      final rig = await RoundRig.pump(tester);
      final cover = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhg'
        'GAWjR9awAAAABJRU5ErkJggg==',
      );
      rig.session.cover = cover;
      await rig.preview();
      rig.session.show(
        const RecordPicture(textureId: 9, size: MediaDimensions(384, 384)),
      );
      await rig.run(300);
      Finder shown() => find.descendant(
        of: find.byKey(ChatRecordRound.pictureKey),
        matching: find.byWidgetPredicate(
          (widget) => widget is Image && widget.image == MemoryImage(cover),
        ),
      );
      expect(shown(), findsOneWidget);
      rig.round.startFlight();
      rig.session.send();
      await tester.pump();
      rig.round.land(() => const Rect.fromLTWH(156, 380, 220, 220));
      for (var at = 0; at < 390; at += 10) {
        expect(shown(), findsOneWidget, reason: 'at $at');
        await tester.pump(const Duration(milliseconds: 10));
      }
      await rig.run(600);
      expect(rig.round.cover, isNull);
    });

    testWidgets('by the same landing place in the row as a voice', (
      tester,
    ) async {
      const id = MediaItemId('r');
      const row = Rect.fromLTWH(156, 380, 220, 220);
      final isThere = ValueNotifier(false);
      addTearDown(isThere.dispose);
      final pictures = <State>{};
      Rect? origin;
      final state = MessageMediaState(
        sendOrigin: (_) {
          final given = origin;
          origin = null;
          return given;
        },
      );
      final rig = await RoundRig.pump(
        tester,
        chatRows: (round) => MessageMediaStateScope(
          state: state,
          child: ValueListenableBuilder(
            valueListenable: isThere,
            builder: (context, isThere, _) => Stack(
              children: [
                if (isThere)
                  Positioned.fromRect(
                    rect: row,
                    child: ChatRecordLanding(
                      flyer: round,
                      kind: SendFlightKind.round,
                      itemId: id,
                      child: _RowPicture(pictures.add),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await rig.lock();
      origin = rig.round.startFlight();
      expect(origin, rig.frame.picture);
      rig.session.send();
      isThere.value = true;
      await tester.pump();
      expect(origin, isNull);
      // The row's picture: the only one there is, over what flies or at home.
      final picture = find.byType(_RowPicture);
      bool isAlong() => find
          .ancestor(of: picture, matching: find.byType(Opacity))
          .evaluate()
          .isNotEmpty;
      // Unseen in its place until the next frame takes it along.
      expect(isAlong(), isFalse);
      expect(
        tester
            .widget<Visibility>(
              find.ancestor(of: picture, matching: find.byType(Visibility)),
            )
            .visible,
        isFalse,
      );
      expect(rig.round.flight.value, RecordFlight.flying);
      // To the very frame the flown picture is over the row: no jump, and no
      // frame without either of the two.
      RecordRoundFrame? last;
      for (var at = 0; at < 400; at += 2) {
        await tester.pump(const Duration(milliseconds: 2));
        if (rig.round.flight.value != RecordFlight.flying) break;
        last = rig.frame;
        expect(picture, findsOneWidget);
        expect(isAlong(), isTrue);
        // The row's own picture goes along, over the flying one.
        final arriving = rig.round.arriving!;
        expect(arriving.rect, last.picture);
        expect(arriving.shown, last.arrival);
      }
      expect(rig.round.flight.value, RecordFlight.landed);
      // It stays over the flown one until that is gone.
      expect(isAlong(), isTrue);
      expect(last!.picture.width, closeTo(220, 0.05));
      expect((last.picture.topLeft - row.topLeft).distance, lessThan(0.05));
      expect(last.arrival, 1);
      expect(rig.frame.picture.width, closeTo(220, 0.01));
      expect(rig.frame.alpha, closeTo(1, 0.05));
      await rig.run(600);
      expect(rig.round.moment.isShown, isFalse);
      expect(isAlong(), isFalse);
      expect(tester.getRect(picture), row);
      expect(pictures, hasLength(1), reason: 'one picture all the way');
    });

    testWidgets('after the row as it moves, and lets go of one that is gone', (
      tester,
    ) async {
      Rect? row = const Rect.fromLTWH(156, 380, 220, 220);
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      rig.session.send();
      await tester.pump();
      rig.round.land(() => row);
      await rig.run(100);
      row = const Rect.fromLTWH(156, 300, 220, 220);
      await rig.run(200);
      expect(rig.frame.picture.top, closeTo(300, 1));
      row = null;
      await rig.run(600);
      expect(rig.round.moment.isShown, isFalse);
    });

    testWidgets('away at once where its row is too far to fly to', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      rig.session.send();
      await tester.pump();
      rig.round.land(() => Rect.zero, flies: false);
      expect(rig.round.flight.value, RecordFlight.none);
      final rest = rig.frame.picture.center;
      await rig.run(50);
      expect(rig.frame.flight, 0);
      expect(rig.frame.picture.center.dx, rest.dx);
      await rig.run(600);
      expect(rig.round.moment.isShown, isFalse);
      // The next one flies again.
      await rig.lock();
      rig.session.send();
      await tester.pump();
      rig.round.land(() => const Rect.fromLTWH(156, 380, 220, 220));
      expect(rig.round.flight.value, RecordFlight.flying);
      await rig.run(600);
    });

    testWidgets('by itself where no row comes', (tester) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      rig.session.send();
      await tester.pump();
      await rig.run(2900);
      expect(rig.round.moment.isShown, isTrue);
      await rig.run(500);
      expect(rig.round.moment.isShown, isFalse);
      expect(rig.round.flight.value, RecordFlight.none);
      // Too late.
      rig.round.land(() => Rect.zero);
      expect(rig.round.moment.isShown, isFalse);
    });

    testWidgets('but waits as long as nobody has taken it', (tester) async {
      final taken = Completer<bool>();
      final rig = await RoundRig.pump(tester, onTake: () => taken.future);
      await rig.lock();
      rig.session.send();
      await tester.pump();
      await rig.run(5000);
      expect(rig.round.flight.value, RecordFlight.waiting);
      // Nobody did: it is in its preview again.
      taken.complete(false);
      await tester.pump();
      await tester.pump();
      expect(rig.record.value.panel, ChatRecordPanel.preview);
      expect(rig.round.flight.value, RecordFlight.none);
      expect(rig.round.moment.leaving, isNull);
      expect(rig.frame.alpha, 1);
    });

    testWidgets('and a new one takes its place', (tester) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      rig.session.send();
      await tester.pump();
      await rig.run(100);
      rig.record.activate();
      await tester.pump();
      await tester.pump();
      expect(rig.round.moment.leaving, isNull);
      expect(rig.round.flight.value, RecordFlight.none);
      expect(rig.round.moment.elapsed, Duration.zero);
    });
  });

  group('two fingers bring the camera nearer', () {
    const near = RecordCamera(canSwitch: true, hasFlash: true, canZoom: true);

    Future<(TestGesture, TestGesture)> pinch(
      WidgetTester tester,
      Offset first,
      Offset last,
    ) async {
      final one = await tester.startGesture(first);
      final two = await tester.startGesture(last);
      return (one, two);
    }

    // Where they come down, and whether each look takes it: TB-19, TB-20.
    for (final (style, name, onCircle, beside) in [
      (ChatRecordStyle.android, 'android', true, false),
      (ChatRecordStyle.ios, 'ios', true, true),
      (ChatRecordStyle.desktop, 'desktop', false, false),
      (ChatRecordStyle.web, 'web', false, false),
    ]) {
      testWidgets('TB-19 TB-20 by the look of $name', (tester) async {
        final rig = await RoundRig.pump(tester, style: style, camera: near);
        await rig.lock();
        final circle = rig.round.place.picture;
        for (final (first, zooms) in [
          (circle.center - const Offset(50, 0), onCircle),
          // In the corner of its square, and so not on it.
          (circle.topLeft + const Offset(4, 4), beside),
        ]) {
          rig.session.zooms.clear();
          final last = circle.center + const Offset(50, 0);
          final (one, two) = await pinch(tester, first, last);
          await two.moveTo(first + (last - first) * 2);
          expect(
            rig.session.zooms,
            zooms ? [closeTo(2, 1e-6)] : isEmpty,
            reason: '$first',
          );
          await one.up();
          await two.up();
          expect(rig.session.zooms, zooms ? [closeTo(2, 1e-6), null] : isEmpty);
        }
      });
    }

    testWidgets('TB-21 the first two alone, until one of them is gone', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester, camera: near);
      await rig.lock();
      final middle = rig.frame.picture.center;
      final (one, two) = await pinch(
        tester,
        middle - const Offset(40, 0),
        middle + const Offset(40, 0),
      );
      final more = await tester.startGesture(middle + const Offset(0, 60));
      await more.moveBy(const Offset(0, 40));
      expect(rig.session.zooms, isEmpty);
      await two.moveBy(const Offset(40, 0));
      expect(rig.session.zooms, [closeTo(1.5, 1e-6)]);
      await one.up();
      expect(rig.session.zooms, [closeTo(1.5, 1e-6), null]);
      await two.moveBy(const Offset(10, 0));
      await more.moveBy(const Offset(10, 0));
      expect(rig.session.zooms, hasLength(2));
      // Another one begins from where they are now.
      final next = await tester.startGesture(middle);
      await next.moveBy(const Offset(-1, 0));
      await next.up();
      await two.up();
      await more.up();
      expect(rig.session.zooms.last, isNull);
      expect(rig.taps, isEmpty);
    });

    testWidgets('TB-22 while a third one holds the button, which stays held', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester, camera: near);
      final press = await rig.hold();
      rig.session.show(RoundRig.front);
      await rig.run(1500);
      final middle = rig.frame.picture.center;
      final (one, two) = await pinch(
        tester,
        middle - const Offset(40, 0),
        middle + const Offset(40, 0),
      );
      for (var i = 0; i < 10; i++) {
        await two.moveBy(const Offset(8, -12));
        await rig.run(10);
      }
      expect(rig.session.zooms, hasLength(10));
      expect(rig.session.phase.value, isA<RecordPhase$RecordingHeld>());
      await one.up();
      await two.up();
      expect(rig.session.phase.value, isA<RecordPhase$RecordingHeld>());
      // And the held one still does what it does.
      await press.up();
      await tester.pump();
      expect(rig.round.moment.leaving, RecordLeaving.sent);
      await rig.run(4000);
    });

    testWidgets('TB-23 only while it records, and not while it changes', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester, camera: near);
      Future<List<double?>> tried() async {
        rig.session.zooms.clear();
        final middle = rig.round.place.picture.center;
        final (one, two) = await pinch(
          tester,
          middle - const Offset(40, 0),
          middle + const Offset(40, 0),
        );
        await two.moveBy(const Offset(40, 0));
        await one.up();
        await two.up();
        return [...rig.session.zooms];
      }

      rig.session.holdsStart = true;
      rig.record.activate();
      await tester.pump();
      await rig.run(300);
      expect(await tried(), isEmpty, reason: 'starting');
      rig.session.open();
      await tester.pump();
      await tester.pump();
      rig.session.show(RoundRig.front);
      await rig.run(300);
      expect(await tried(), hasLength(2), reason: 'recording');
      rig.session.holdsSwitch = true;
      rig.round.switchCamera();
      await rig.run(50);
      expect(await tried(), isEmpty, reason: 'changing');
      rig.session.endSwitch(near);
      await rig.run(700);
      expect(await tried(), hasLength(2), reason: 'changed');
      rig.session.pause();
      await rig.run(300);
      expect(await tried(), isEmpty, reason: 'paused');
    });

    testWidgets('TB-24 and lets go as the chat closes', (tester) async {
      final rig = await RoundRig.pump(tester, camera: near);
      await rig.lock();
      final middle = rig.frame.picture.center;
      final (_, two) = await pinch(
        tester,
        middle - const Offset(40, 0),
        middle + const Offset(40, 0),
      );
      await two.moveBy(const Offset(40, 0));
      await tester.pumpWidget(const SizedBox());
      expect(rig.session.zooms.last, isNull);
    });

    testWidgets('of a camera that does not come nearer does nothing', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      expect(rig.round.canZoom, isFalse);
      rig.round.zoom(2);
      expect(rig.session.zooms, isEmpty);
    });
  });

  group('the camera', () {
    testWidgets('changes once in a burst of taps', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      final button = find.bySemanticsLabel('Switch camera');
      rig.session.holdsSwitch = true;
      for (var i = 0; i < 6; i++) {
        await tester.tap(button, warnIfMissed: false);
        await rig.run(30);
      }
      expect(rig.switches, 1);
      expect(rig.frame.turn, isNot(0));
      expect(rig.frame.cover, 1);
      // Turned, but the other camera is not there yet.
      await rig.run(700);
      await tester.tap(button, warnIfMissed: false);
      expect(rig.switches, 1);
      expect(rig.frame.cover, 1);
      rig.session.endSwitch(const RecordCamera(canSwitch: true));
      await rig.run(200);
      expect(rig.frame.cover, 0);
      await tester.tap(button);
      await tester.pump();
      expect(rig.switches, 2);
      rig.session.endSwitch(const RecordCamera(canSwitch: true));
      await rig.run(700);
      semantics.dispose();
    });

    testWidgets('that changes at once still turns once in a burst', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      for (var i = 0; i < 6; i++) {
        rig.round.switchCamera();
        await rig.run(30);
      }
      expect(rig.switches, 1);
    });

    testWidgets('turns whoever changed it', (tester) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      rig.session
        ..holdsSwitch = true
        ..switchCamera();
      await rig.run(100);
      expect(rig.frame.turn, isNot(0));
      expect(rig.frame.cover, 1);
    });

    testWidgets('that fails to change is the old one, free again', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      rig.session.holdsSwitch = true;
      final before = rig.camera!;
      rig.round.switchCamera();
      await tester.pump();
      rig.session.endSwitch(before);
      await rig.run(800);
      expect(rig.frame.cover, 0);
      expect(rig.round.canSwitchCamera, isTrue);
    });

    testWidgets('of another chat\'s recording is not told anything', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      rig.session.start('another chat');
      await tester.pump();
      rig.record
        ..switchCamera()
        ..setFlash(on: true);
      expect(rig.switches, 0);
      expect(rig.flashes, isEmpty);
    });

    testWidgets('has a light that is told on and off, once a burst', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byKey(ChatRecordRound.flashKey));
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(rig.flashes, [true]);
      await rig.run(400);
      expect(find.bySemanticsLabel('Turn the flash on'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Turn the flash off'));
      await tester.pump();
      expect(rig.flashes, [true, false]);
      semantics.dispose();
    });

    testWidgets('TB-16 has its buttons while it opens, one camera no change', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      rig.session.holdsStart = true;
      await rig.hold();
      expect(rig.record.value.phase, isA<RecordPhase$Starting>());
      await rig.run(200);
      expect(rig.frame.buttons, 1);
      expect(find.byKey(ChatRecordRound.switchKey), findsOneWidget);
      expect(
        tester.getRect(find.byKey(ChatRecordRound.switchKey)),
        const Rect.fromLTWH(7, 589, 44, 44),
      );
      expect(find.byKey(ChatRecordRound.flashKey), findsOneWidget);

      final one = await RoundRig.pump(
        tester,
        camera: const RecordCamera(hasFlash: true, lightsScreen: true),
      );
      one.session.holdsStart = true;
      await one.hold();
      await one.run(200);
      expect(find.byKey(ChatRecordRound.switchKey), findsNothing);
      expect(find.byKey(ChatRecordRound.flashKey), findsOneWidget);
    });

    testWidgets('TB-18 tapped while it opens it does nothing, then or later', (
      tester,
    ) async {
      final rig = await RoundRig.pump(tester);
      rig.session.holdsStart = true;
      rig.record.activate();
      await tester.pump();
      await rig.run(300);
      expect(rig.record.value.phase, isA<RecordPhase$Starting>());
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(ChatRecordRound.switchKey));
        await tester.tap(find.byKey(ChatRecordRound.flashKey));
        await rig.run(20);
      }
      // A skin of the host's own asks the controller.
      rig.record
        ..switchCamera()
        ..setFlash(on: true);
      expect(rig.round.canSwitchCamera, isFalse);
      expect(rig.frame.turn, 0);
      expect(rig.round.camera.isFlashOn, isFalse);
      rig.session.open();
      await tester.pump();
      await tester.pump();
      rig.session.show(RoundRig.front);
      await tester.pump(const Duration(milliseconds: 10));
      expect(rig.record.value.isRecording, isTrue);
      expect(rig.switches, 0);
      expect(rig.flashes, isEmpty);
      expect(rig.taps, isEmpty);
      // The first tap counts at once.
      await tester.tap(find.byKey(ChatRecordRound.flashKey));
      await tester.pump();
      expect(rig.flashes, [true]);
      await tester.tap(find.byKey(ChatRecordRound.switchKey));
      await rig.run(20);
      expect(rig.switches, 1);
      await rig.run(800);
    });

    testWidgets('of the front lights with the screen', (tester) async {
      final rig = await RoundRig.pump(
        tester,
        camera: const RecordCamera(hasFlash: true, lightsScreen: true),
      );
      await rig.lock();
      rig.record.setFlash(on: true);
      await rig.run(330);
      expect(rig.frame.light, 1);
      rig.record.setFlash(on: false);
      await rig.run(250);
      expect(rig.frame.light, 0);
    });

    for (final (how, end) in <(String, void Function(RoundRig))>[
      ('the button', (rig) => rig.round.toggleFlash()),
      ('a pause', (rig) => rig.session.pause()),
      ('the end', (rig) => rig.session.stopToPreview()),
      ('sending', (rig) => rig.session.send()),
      ('cancelling', (rig) => rig.session.cancel()),
      ('the chat that closes', (rig) => rig.round.dispose()),
      (
        'the other camera',
        (rig) {
          rig.session.holdsSwitch = true;
          rig.round.switchCamera();
        },
      ),
    ]) {
      testWidgets('makes the screen bright until $how', (tester) async {
        final rig = await RoundRig.pump(
          tester,
          camera: const RecordCamera(
            canSwitch: true,
            hasFlash: true,
            lightsScreen: true,
          ),
        );
        await rig.lock();
        expect(rig.lights, isEmpty);
        rig.round.toggleFlash();
        await rig.run(400);
        expect(rig.lights, [true]);
        end(rig);
        expect(rig.lights, [true, false]);
        await tester.pumpWidget(const SizedBox());
        expect(rig.lights, [true, false]);
      });
    }

    testWidgets('of its own does not touch the screen', (tester) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      rig.round.toggleFlash();
      await rig.run(400);
      expect(rig.camera!.isFlashOn, isTrue);
      expect(rig.lights, isEmpty);
      expect(rig.frame.light, 0);
    });

    testWidgets('has only the buttons it can answer', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await RoundRig.pump(
        tester,
        camera: const RecordCamera(canSwitch: true),
      );
      await rig.lock();
      expect(find.bySemanticsLabel('Switch camera'), findsOneWidget);
      expect(find.bySemanticsLabel('Turn the flash on'), findsNothing);

      final bare = await RoundRig.pump(tester, camera: const RecordCamera());
      await bare.lock();
      expect(find.bySemanticsLabel('Switch camera'), findsNothing);
      semantics.dispose();
    });

    testWidgets('has none once the recording is over', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await RoundRig.pump(tester);
      await rig.preview();
      expect(find.bySemanticsLabel('Switch camera'), findsNothing);
      rig.round.switchCamera();
      expect(rig.switches, 0);
      semantics.dispose();
    });

    testWidgets('buttons are over the composer, mirrored with the row', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      expect(
        tester.getRect(find.byKey(ChatRecordRound.switchKey)),
        const Rect.fromLTWH(7, 589, 44, 44),
      );
      final other = await RoundRig.pump(tester, direction: TextDirection.rtl);
      await other.lock();
      expect(
        tester.getRect(find.byKey(ChatRecordRound.switchKey)),
        const Rect.fromLTWH(333, 589, 44, 44),
      );
      semantics.dispose();
    });
  });

  testWidgets('the chat behind it takes no touch until it goes', (
    tester,
  ) async {
    final rig = await RoundRig.pump(tester);
    await rig.lock();
    await tester.tapAt(const Offset(190, 20));
    expect(rig.taps, isEmpty);
    rig.skin.cancel();
    await tester.pump();
    await tester.tapAt(const Offset(190, 20));
    expect(rig.taps, ['chat']);

    final desk = await RoundRig.pump(tester, style: ChatRecordStyle.desktop);
    await desk.lock();
    await tester.tapAt(const Offset(190, 20));
    expect(desk.taps, ['chat']);
  });

  group('a host replaces', () {
    testWidgets('every part with its own', (tester) async {
      Widget part(String name) => Text(name, textDirection: TextDirection.ltr);
      final rig = await RoundRig.pump(
        tester,
        pictureBuilder: (_, _) => part('picture'),
        placeholderBuilder: (_, _) => part('placeholder'),
        coverBuilder: (_, _) => part('cover'),
        ringBuilder: (_, _) => part('ring'),
        veilBuilder: (_, _) => part('veil'),
        cameraBuilder: (_, _) => part('camera'),
        arrivalBuilder: (_, _) => part('arrival'),
      );
      await rig.hold();
      await rig.run(300);
      for (final name in ['placeholder', 'cover', 'ring', 'veil', 'camera']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      rig.session.show(RoundRig.front);
      await rig.run(300);
      expect(find.text('picture'), findsOneWidget);
      expect(find.byType(Texture), findsNothing);
      expect(find.text('arrival'), findsNothing);
      rig.session.send();
      await tester.pump();
      rig.round.land(() => const Rect.fromLTWH(156, 380, 220, 220));
      await rig.run(100);
      expect(find.text('arrival'), findsOneWidget);
      await rig.run(600);
    });

    testWidgets('the numbers while it is there', (tester) async {
      final rig = await RoundRig.pump(tester);
      await rig.lock();
      rig.skin.style = rig.skin.style.copyWith(
        round: rig.skin.style.round.copyWith(margin: 60, withoutCamera: true),
      );
      await tester.pump();
      expect(rig.frame.picture.width, 264);
      expect(find.byKey(ChatRecordRound.switchKey), findsNothing);
    });

    testWidgets('the colours', (tester) async {
      const ring = Color(0xFF00FF00);
      final base = ChromeThemeData.fromPalette(const ChromePalette.light());
      final rig = await RoundRig.pump(
        tester,
        theme: base.copyWith(
          record: base.record.copyWith(
            round: base.record.round.copyWith(ring: ring),
          ),
        ),
      );
      await rig.lock();
      final pixels = await _pixels(tester);
      // The ring is 7.5 out of the circle, at its top.
      expect(pixels(const Offset(194, 133.5)), ring);
    });
  });

  testWidgets('every platform records, previews and sends', (tester) async {
    for (final style in [
      ChatRecordStyle.android,
      ChatRecordStyle.ios,
      ChatRecordStyle.desktop,
      ChatRecordStyle.web,
    ]) {
      final rig = await RoundRig.pump(tester, style: style);
      await rig.preview();
      expect(tester.takeException(), isNull);
      expectChromeText(tester);
      rig.session.send();
      await tester.pump();
      await rig.run(4000);
      expect(rig.round.moment.isShown, isFalse);
    }
  });

  testWidgets('it lets go of everything', (tester) async {
    final rig = await RoundRig.pump(tester);
    await rig.lock();
    await tester.pumpWidget(const SizedBox());
    rig.round.dispose();
    rig.round
      ..switchCamera()
      ..toggleFlash()
      ..land(() => Rect.zero);
    rig.session.show(RoundRig.front);
    expect(rig.switches, 0);
  });
}

Future<Color Function(Offset)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderBox>(find.byType(WidgetsApp));
  final layer =
      boundary.debugLayer ?? tester.binding.renderViews.first.debugLayer!;
  late final ByteData bytes;
  late int width;
  await tester.runAsync(() async {
    final image = await (layer as OffsetLayer).toImage(
      Offset.zero & const Size(384, 700),
    );
    width = image.width;
    bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
  });
  Color colorAt(Offset at) {
    final i = (at.dy.floor() * width + at.dx.floor()) * 4;
    return Color.fromARGB(
      bytes.getUint8(i + 3),
      bytes.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    );
  }

  return colorAt;
}

/// A row's picture that tells of every state made for it.
class _RowPicture extends StatefulWidget {
  const _RowPicture(this.onMade);

  final ValueChanged<State> onMade;

  @override
  State<_RowPicture> createState() => _RowPictureState();
}

class _RowPictureState extends State<_RowPicture> {
  @override
  void initState() {
    super.initState();
    widget.onMade(this);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// What a camera might show: areas a blur runs together.
class _Frames extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF3A6EA5),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.6, size.width, size.height * 0.4),
      Paint()..color = const Color(0xFF5E8C3A),
    );
    canvas.drawCircle(
      size.center(Offset.zero),
      size.width / 5,
      Paint()..color = const Color(0xFFE8C9A0),
    );
  }

  @override
  bool shouldRepaint(_Frames oldDelegate) => false;
}

/// What the stage draws.
Future<Uint8List> _stagePixels(WidgetTester tester) async {
  final stage = tester.renderObject<RenderRepaintBoundary>(
    find
        .descendant(
          of: find.byType(ChatRecordRound),
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  return (await tester.runAsync(() async {
    final image = await stage.toImage(pixelRatio: 2);
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }))!;
}
