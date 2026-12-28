/// The viewer a photo or a video opened once is looked at in: what it says,
/// its mark and hint, how it goes.
///
/// **Seam:** `ViewOncePictureSurface.open` over a page with an
/// `AssetCacheProvider` of a `FakeAssetProducer`, and the rig's controller.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/src/view_once/skin/view_once_picture_row.dart'
    show ViewOncePictureCover;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OpacityLayer;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeAssetProducer, FakeSoundArbiter;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

import '../view_once_rig.dart';

final class _Rig {
  _Rig(
    this.tester,
    this.platform,
    this.request, {
    DateTime Function() now = DateTime.now,
  }) : once = ViewOnceRig(policy: ViewOncePolicy.of(platform), now: now);

  static Future<_Rig> pump(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.android,
    ViewOnceKind kind = ViewOnceKind.photo,
    bool isIncoming = true,
    bool opens = true,
    PlayerPool? players,
    MediaLifetime lifetime = MediaLifetime.once,
    MediaCountdown? countdown,
    DateTime Function() now = DateTime.now,
    ViewOncePictureRow? row,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final rig =
        _Rig(
            tester,
            platform,
            ViewOnceRig.request(
              kind: kind,
              isIncoming: isIncoming,
              lifetime: lifetime,
              countdown: countdown,
            ),
            now: now,
          )
          ..players = players
          ..row = row;
    addTearDown(rig.once.once.dispose);
    addTearDown(rig._cache.dispose);
    addTearDown(rig.field.dispose);
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: ChromeStringsPresets.english,
        child: ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: AssetCacheProvider(
            scope: rig._cache,
            child: MaterialApp(
              navigatorKey: rig.navigator,
              home: Focus(
                focusNode: rig.field,
                autofocus: true,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    if (opens) await rig.open();
    return rig;
  }

  final WidgetTester tester;
  final SoundPlatform platform;
  final ViewOnceRig once;
  final ViewOnceRequest request;
  final GlobalKey<NavigatorState> navigator = GlobalKey();
  PlayerPool? players;

  /// What its cell draws; without it, it has no cell.
  ViewOncePictureRow? row;

  /// Where the cell is.
  static const Rect cell = Rect.fromLTWH(10, 300, 100, 100);
  final FocusNode field = FocusNode();
  final AssetCacheScope _cache = AssetCacheScope(producer: FakeAssetProducer());
  final List<ViewOnceRefusal> refused = [];

  Future<void> open({Duration time = const Duration(seconds: 1)}) async {
    final item = request.entry.item;
    unawaited(
      ViewOncePictureSurface.open(
        navigator.currentState!.overlay!.context,
        once: once.once,
        request: request,
        style: ViewOnceStyle.of(platform),
        tap: MediaViewerRequest(
          messageId: request.entry.messageId,
          items: [item.id],
          index: 0,
          originRect: cell,
          rectOf: (_) => row == null ? null : cell,
        ),
        chat: ChatMediaViewerContext(
          chatId: 'chat-1',
          players: players,
          entriesOf: (id) => [
            ChatMediaEntry(
              messageId: id,
              item: item,
              sender: 'Ada',
              date: DateTime(2026),
              caption: 'By the lake',
            ),
          ],
        ),
        row: () => row,
        onRefused: refused.add,
      ),
    );
    await run(time);
  }

  /// What each step of [run] does besides.
  void Function(Duration step)? onStep;

  Future<void> run(Duration time) async {
    const step = Duration(milliseconds: 20);
    for (var left = time; left > Duration.zero; left -= step) {
      onStep?.call(step);
      await tester.pump(step);
    }
  }

  MediaViewer get viewer => tester.widget(find.byType(MediaViewer));
  Finder get mark => find.byKey(ViewOncePictureSurface.markKey);
}

void main() {
  final strings = ChromeStringsPresets.english.viewOnce!;

  for (final (kind, title, hint) in [
    (ViewOnceKind.photo, strings.veiled.photo, strings.photoHint),
    (ViewOnceKind.video, strings.veiled.video, strings.videoHint),
  ]) {
    testWidgets('${kind.name}: it says what it is, never whose, with its '
        'caption, and offers nothing to do with it', (tester) async {
      await _Rig.pump(tester, kind: kind);
      expect(find.byType(MediaViewer), findsOneWidget);
      expect(find.text(title), findsOneWidget);
      expect(find.text('Ada'), findsNothing);
      expect(find.text('By the lake'), findsOneWidget);
      expect(find.byKey(const ValueKey('mpx-viewer-more')), findsNothing);
      expect(find.byKey(const ValueKey('mpx-viewer-strip')), findsNothing);
      expectChromeText(tester, within: find.byType(MediaViewer));
    });

    testWidgets('${kind.name}: the hint points at the mark, from under it', (
      tester,
    ) async {
      final rig = await _Rig.pump(tester, kind: kind);
      final words = find.textContaining(hint, findRichText: true);
      expect(words, findsOneWidget);
      final mark = tester.getRect(rig.mark);
      expect(mark.right, greaterThan(300));
      expect(tester.getRect(words).top, greaterThan(mark.bottom));
      await rig.run(const Duration(seconds: 4));
      expect(words, findsNothing);
    });

    testWidgets('${kind.name}: it is opened as it is seen, and spent as the '
        'viewer closes', (tester) async {
      final rig = await _Rig.pump(tester, kind: kind);
      expect(rig.once.phase, ViewOncePhase.playing);
      expect(rig.once.marked, [1]);
      expect(rig.once.spent, isEmpty);
      expect(rig.once.device.guarded?.isHidden, isTrue);
      await tester.tap(find.byKey(const ValueKey('mpx-viewer-back')));
      await tester.pump();
      expect(rig.once.spent, [rig.request]);
      await rig.run(const Duration(seconds: 1));
      expect(find.byType(MediaViewer), findsNothing);
      expect(rig.once.once.value, isA<ViewOnceState$Closed>());
      expect(rig.once.device.guarded, isNull);
      expect(rig.once.spent, hasLength(1));
    });
  }

  testWidgets('a system back closes it without a question', (tester) async {
    final rig = await _Rig.pump(tester);
    await tester.binding.handlePopRoute();
    await rig.run(const Duration(seconds: 1));
    expect(find.byType(ChromeAlert), findsNothing);
    expect(find.byType(MediaViewer), findsNothing);
    expect(rig.once.spent, hasLength(1));
  });

  testWidgets('a spent picture does not go back to its row, the sender\'s '
      'does', (tester) async {
    final got = await _Rig.pump(tester);
    expect(got.viewer.bridge!.originOf(0), isNull);
    await tester.pumpWidget(const SizedBox());
    final sent = await _Rig.pump(tester, isIncoming: false);
    expect(sent.viewer.bridge!.originOf(0), isNotNull);
    await tester.tap(find.byKey(const ValueKey('mpx-viewer-back')));
    await sent.run(const Duration(seconds: 1));
    expect(sent.once.spent, isEmpty);
    expect(sent.once.marked, isEmpty);
  });

  testWidgets('a burst of presses on the mark ends as its last one says', (
    tester,
  ) async {
    final rig = await _Rig.pump(tester);
    await rig.run(const Duration(seconds: 4));
    bool tells() => switch (rig.once.once.value) {
      ViewOnceState$Shown(:final isHintShown) => isHintShown,
      _ => false,
    };
    expect(tells(), isFalse);
    for (var press = 1; press <= 5; press++) {
      await tester.tap(rig.mark);
      await tester.pump(const Duration(milliseconds: 10));
      expect(tells(), press.isOdd);
    }
    await rig.run(const Duration(milliseconds: 500));
    expect(find.byType(ViewOnceHint), findsOneWidget);
    await rig.run(const Duration(seconds: 4));
    expect(tells(), isFalse);
  });

  testWidgets('the hint hides with the viewer\'s controls', (tester) async {
    final rig = await _Rig.pump(tester, platform: SoundPlatform.desktop);
    double shown() => tester
        .widget<AnimatedOpacity>(
          find.ancestor(
            of: find.byType(ViewOnceHint),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;
    expect(shown(), 1);
    rig.viewer.controller!.controlsVisible = false;
    await tester.pump();
    expect(shown(), 0);
  });

  group('the end of a video', () {
    const length = Duration(seconds: 20);

    Future<(_Rig, FakePlayerEngine)> pump(
      WidgetTester tester, {
      SoundPlatform platform = SoundPlatform.android,
      bool isIncoming = true,
      bool countsOwn = false,
    }) async {
      final backend = FakePlayerBackend(duration: length);
      final players = PlayerPool(backend: backend, arbiter: FakeSoundArbiter());
      final rig = await _Rig.pump(
        tester,
        platform: platform,
        kind: ViewOnceKind.video,
        isIncoming: isIncoming,
        players: players,
        opens: false,
      );
      if (countsOwn) {
        rig.once.once.policy = rig.once.once.policy.copyWith(
          counts: ViewOnceSide.both,
        );
      }
      await rig.open();
      final engine = backend.created.last;
      rig.onStep = engine.advance;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        players.dispose();
        await tester.pump(const Duration(seconds: 10));
      });
      return (rig, engine);
    }

    for (final (platform, isIncoming, countsOwn, closes) in [
      (SoundPlatform.android, true, false, true),
      (SoundPlatform.android, false, true, true),
      (SoundPlatform.android, false, false, false),
      (SoundPlatform.desktop, true, false, true),
      (SoundPlatform.desktop, false, false, false),
      (SoundPlatform.ios, true, false, false),
      (SoundPlatform.ios, false, false, false),
    ]) {
      testWidgets('${platform.name}, ${isIncoming ? 'received' : 'sent'}'
          '${countsOwn ? ', the own view counting' : ''}: it '
          '${closes ? 'closes and is spent' : 'starts again'}', (tester) async {
        final (rig, engine) = await pump(
          tester,
          platform: platform,
          isIncoming: isIncoming,
          countsOwn: countsOwn,
        );
        await rig.run(const Duration(seconds: 17));
        expect(find.byType(MediaViewer), findsOneWidget);
        expect(rig.once.spent, isEmpty);
        await rig.run(const Duration(seconds: 5));
        if (closes) {
          expect(find.byType(MediaViewer), findsNothing);
          expect(rig.once.spent, [rig.request]);
          expect(rig.once.once.value, isA<ViewOnceState$Closed>());
        } else {
          expect(find.byType(MediaViewer), findsOneWidget);
          expect(rig.once.spent, isEmpty);
          expect(engine.state.value.playing, isTrue);
          expect(engine.position, lessThan(const Duration(seconds: 5)));
        }
      });
    }

    testWidgets('its last picture stays until the viewer has closed', (
      tester,
    ) async {
      final (rig, engine) = await pump(tester);
      for (
        var frame = 0;
        frame < 1100 && engine.state.value.phase != PlayerPhase.ended;
        frame++
      ) {
        await rig.run(const Duration(milliseconds: 20));
      }
      expect(rig.once.once.value, isA<ViewOnceState$Leaving>());
      expect(engine.position, length);
      expect(rig.viewer.controller!.controlsVisible, isFalse);
      await rig.run(const Duration(seconds: 1));
      expect(find.byType(MediaViewer), findsNothing);
    });

    testWidgets('one the user sent closes at the end of the pass in which '
        'someone else opened it', (tester) async {
      final (rig, _) = await pump(tester, isIncoming: false);
      await rig.run(const Duration(seconds: 25));
      expect(find.byType(MediaViewer), findsOneWidget);
      rig.once.once.gone();
      await rig.run(const Duration(seconds: 5));
      expect(find.byType(MediaViewer), findsOneWidget);
      await rig.run(const Duration(seconds: 15));
      expect(find.byType(MediaViewer), findsNothing);
      expect(rig.once.spent, isEmpty);
    });

    testWidgets('a move by hand is no end', (tester) async {
      final (rig, engine) = await pump(tester);
      await rig.run(const Duration(seconds: 1));
      engine.seekTo(const Duration(milliseconds: 19800));
      await rig.run(const Duration(milliseconds: 100));
      engine.seekTo(Duration.zero);
      await rig.run(const Duration(seconds: 3));
      expect(find.byType(MediaViewer), findsOneWidget);
    });
  });

  group('for some seconds', () {
    const lifetime = MediaLifetime.seconds(10);
    final start = DateTime.utc(2026, 5, 4, 12);
    late DateTime now;
    setUp(() => now = start);

    Future<_Rig> pump(
      WidgetTester tester, {
      SoundPlatform platform = SoundPlatform.android,
      ViewOnceKind kind = ViewOnceKind.photo,
      bool isIncoming = true,
      PlayerPool? players,
    }) async {
      final rig = await _Rig.pump(
        tester,
        platform: platform,
        kind: kind,
        isIncoming: isIncoming,
        players: players,
        lifetime: lifetime,
        now: () => now,
      );
      rig.onStep = (step) => now = now.add(step);
      return rig;
    }

    for (final (platform, says) in [
      (SoundPlatform.android, null),
      (SoundPlatform.ios, null),
      (SoundPlatform.desktop, '7s'),
    ]) {
      testWidgets('${platform.name}: the mark burns down, no hint, no press', (
        tester,
      ) async {
        final rig = await pump(tester, platform: platform);
        await rig.run(const Duration(seconds: 3));
        final ring = tester.widget<MediaCountdownRing>(
          find.byType(MediaCountdownRing),
        );
        expect(ring.running!.countdown.endsAt, rig.once.counting.single.endsAt);
        expect(
          find.descendant(of: rig.mark, matching: find.byType(ChromeIcon)),
          says == null ? findsOneWidget : findsNothing,
        );
        if (says != null) expect(find.text(says), findsOneWidget);
        await tester.tap(rig.mark, warnIfMissed: false);
        await rig.run(const Duration(milliseconds: 100));
        expect(find.byType(ViewOnceHint), findsNothing);
        expect(
          find.descendant(
            of: find.byType(MediaViewer),
            matching: find.ancestor(
              of: rig.mark,
              matching: find.byType(ChromeInk),
            ),
          ),
          findsNothing,
        );
      });
    }

    for (final (platform, shows) in [
      (SoundPlatform.android, false),
      (SoundPlatform.ios, true),
      (SoundPlatform.desktop, false),
    ]) {
      testWidgets('${platform.name}: one the user sent, that nobody opened, '
          '${shows ? 'has a whole ring' : 'has no mark'}', (tester) async {
        final rig = await pump(tester, platform: platform, isIncoming: false);
        await rig.run(const Duration(seconds: 1));
        final ring = find.byType(MediaCountdownRing);
        expect(ring, shows ? findsOneWidget : findsNothing);
        if (shows) {
          expect(tester.widget<MediaCountdownRing>(ring).running, isNull);
        }
        expect(tester.hasRunningAnimations, isFalse);
      });
    }

    testWidgets('closed before its end it goes back to its row, unspent', (
      tester,
    ) async {
      final rig = await pump(tester);
      expect(rig.viewer.bridge!.originOf(0), isNotNull);
      await tester.tap(find.byKey(const ValueKey('mpx-viewer-back')));
      await rig.run(const Duration(seconds: 1));
      expect(find.byType(MediaViewer), findsNothing);
      expect(rig.once.spent, isEmpty);
    });

    testWidgets('a photo closes at its end', (tester) async {
      final rig = await pump(tester);
      await rig.run(const Duration(seconds: 8));
      expect(find.byType(MediaViewer), findsOneWidget);
      await rig.run(const Duration(seconds: 3));
      expect(find.byType(MediaViewer), findsNothing);
      expect(rig.once.spent, hasLength(1));
    });

    testWidgets('a video longer than its time closes when it was played '
        'through', (tester) async {
      final backend = FakePlayerBackend(duration: const Duration(seconds: 20));
      final players = PlayerPool(backend: backend, arbiter: FakeSoundArbiter());
      final rig = await pump(
        tester,
        kind: ViewOnceKind.video,
        players: players,
      );
      rig.onStep = (step) {
        now = now.add(step);
        backend.created.last.advance(step);
      };
      await rig.run(const Duration(seconds: 15));
      expect(find.byType(MediaViewer), findsOneWidget);
      expect(rig.once.once.isOverdue, isTrue);
      await rig.run(const Duration(seconds: 7));
      expect(find.byType(MediaViewer), findsNothing);
      expect(rig.once.spent, hasLength(1));
      await tester.pumpWidget(const SizedBox());
      players.dispose();
      await tester.pump(const Duration(seconds: 10));
    });
  });

  testWidgets('a video is seen from its first frame on: one that cannot be '
      'played is not spent', (tester) async {
    for (final plays in [false, true]) {
      final backend = FakePlayerBackend(autoFirstFrame: false);
      final players = PlayerPool(backend: backend, arbiter: FakeSoundArbiter());
      final rig = await _Rig.pump(
        tester,
        kind: ViewOnceKind.video,
        players: players,
      );
      expect(rig.once.phase, ViewOncePhase.loading);
      expect(rig.once.marked, isEmpty);
      if (plays) {
        backend.created.last.renderFirstFrame();
        await rig.run(const Duration(milliseconds: 100));
        expect(rig.once.marked, [1]);
      }
      await tester.tap(find.byKey(const ValueKey('mpx-viewer-back')));
      await rig.run(const Duration(seconds: 1));
      expect(rig.once.spent, hasLength(plays ? 1 : 0));
      await tester.pumpWidget(const SizedBox());
      players.dispose();
      await tester.pump(const Duration(seconds: 10));
    }
  });

  group('out of its cell and back', () {
    const parts = {
      'veil': Size(100, 100),
      'control': Size(50, 50),
      'corner': Size(20, 20),
      'time': Size(30, 10),
    };
    Widget part(String name, [Alignment alignment = Alignment.center]) => Align(
      alignment: alignment,
      child: SizedBox.fromSize(key: ValueKey(name), size: parts[name]),
    );
    ViewOncePictureRow row() => ViewOncePictureRow(
      size: _Rig.cell.size,
      veil: part('veil'),
      control: part('control'),
      corner: part('corner', Alignment.topLeft),
      time: part('time', Alignment.bottomRight),
    );

    Rect at(WidgetTester tester, String name) =>
        tester.getRect(find.byKey(ValueKey(name)));

    // How far from its cell the picture is, by the place of what covers it.
    double away(WidgetTester tester) =>
        (at(tester, 'veil').width - _Rig.cell.width) / (400 - _Rig.cell.width);

    double cover(WidgetTester tester) =>
        1 -
        tester
            .widget<ViewOncePictureCover>(find.byType(ViewOncePictureCover))
            .away
            .value;

    testWidgets('Android: the place and the cover keep one time, 250 ms there '
        'and back, slowing down', (tester) async {
      final rig = await _Rig.pump(
        tester,
        isIncoming: false,
        row: row(),
        opens: false,
      );
      await rig.open(time: const Duration(milliseconds: 20));
      Future<List<(double, double)>> follow() async {
        final track = <(double, double)>[];
        for (var i = 0; i < 40; i++) {
          if (find.byType(ViewOncePictureCover).evaluate().isEmpty) break;
          track.add((away(tester), cover(tester)));
          await tester.pump(const Duration(milliseconds: 10));
        }
        return track;
      }

      // The most a frame of 10 ms goes: 1 - (1 - 10/250)^2.
      const most = 0.0785;
      void smooth(List<(double, double)> track) {
        for (final (index, (place, veil)) in track.indexed) {
          expect(veil, closeTo(1 - place, 0.01), reason: 'frame $index');
          if (index == 0) continue;
          expect((place - track[index - 1].$1).abs(), lessThan(most));
        }
      }

      for (var i = 0; i < 5; i++) {
        if (find.byType(ViewOncePictureCover).evaluate().isNotEmpty) break;
        await tester.pump(const Duration(milliseconds: 10));
      }
      final there = await follow();
      smooth(there);
      expect(there.first.$1, lessThan(most));
      expect(there.last.$1, closeTo(1, 1e-6));
      await rig.run(const Duration(seconds: 1));

      await tester.tap(find.byKey(const ValueKey('mpx-viewer-back')));
      await tester.pump();
      final back = await follow();
      smooth(back);
      expect(back.first.$1, closeTo(1, 1e-6));
      expect(back.last.$1, lessThan(0.01));
      expect(back, hasLength(inInclusiveRange(25, 27)));
      expect(rig.once.spent, isEmpty);
    });

    testWidgets('a cover that fades itself flies without a layer to fade it; '
        'any other is faded by one', (tester) async {
      Future<List<int?>> layersWith(Widget veil) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: ViewOncePictureCover(
              row: ViewOncePictureRow(size: const Size(100, 100), veil: veil),
              away: const AlwaysStoppedAnimation(0.25),
            ),
          ),
        );
        return [
          for (final layer in tester.layers.whereType<OpacityLayer>())
            layer.alpha,
        ];
      }

      expect(await layersWith(const _SelfFading()), isEmpty);
      expect(
        await layersWith(
          const ColoredBox(key: ValueKey('host'), color: Color(0xFF123456)),
        ),
        [191],
      );
    });

    testWidgets('its marks keep their corners and their shape', (tester) async {
      final rig = await _Rig.pump(
        tester,
        isIncoming: false,
        row: row(),
        opens: false,
      );
      await rig.open(time: const Duration(milliseconds: 100));
      final veil = at(tester, 'veil');
      expect(veil.width, inExclusiveRange(100, 400));
      expect(
        at(tester, 'corner').topLeft,
        offsetMoreOrLessEquals(veil.topLeft),
      );
      expect(
        at(tester, 'time').bottomRight,
        offsetMoreOrLessEquals(veil.bottomRight),
      );
      expect(at(tester, 'control').center, offsetMoreOrLessEquals(veil.center));
      for (final MapEntry(key: name, value: size) in parts.entries) {
        if (name == 'veil') continue;
        final it = at(tester, name).size;
        expect(it.aspectRatio, closeTo(size.aspectRatio, 1e-6), reason: name);
      }
      await rig.run(const Duration(seconds: 1));
    });

    testWidgets('it lands in the cell as that is by then', (tester) async {
      final rig = await _Rig.pump(tester, isIncoming: false, row: row());
      rig.row = ViewOncePictureRow(
        size: _Rig.cell.size,
        control: const SizedBox.expand(key: ValueKey('later')),
      );
      await tester.tap(find.byKey(const ValueKey('mpx-viewer-back')));
      await tester.pump();
      expect(find.byKey(const ValueKey('later')), findsOneWidget);
      expect(find.byKey(const ValueKey('veil')), findsNothing);
      await rig.run(const Duration(seconds: 1));
    });

    test('a host has its own times, and one for each kind', () {
      const slow = Duration(seconds: 1);
      final style = ViewOnceStyle.android.copyWith(
        roundMotion: const ViewOnceMotion(open: slow),
        pictureMotion: const ViewOncePictureMotion(back: slow),
      );
      expect(style.motionOf(isRound: true).open, slow);
      expect(style.motionOf(isRound: false).open, isNot(slow));
      final viewer = style.pictureMotion!.over(ViewerPolicy.$Android);
      expect(viewer.closeDuration, slow);
      expect(viewer.openDuration, const Duration(milliseconds: 250));
      expect(ViewOnceStyle.ios.pictureMotion, isNull);
    });
  });

  testWidgets('it closes the keyboard and does not bring it back', (
    tester,
  ) async {
    final rig = await _Rig.pump(tester, opens: false);
    await tester.pump();
    expect(rig.field.hasPrimaryFocus, isTrue);
    await rig.open();
    expect(rig.field.hasFocus, isFalse);
    await tester.tap(find.byKey(const ValueKey('mpx-viewer-back')));
    await rig.run(const Duration(seconds: 1));
    expect(rig.field.hasPrimaryFocus, isFalse);
  });

  testWidgets('a route that goes by itself takes the item with it', (
    tester,
  ) async {
    final rig = await _Rig.pump(tester);
    rig.navigator.currentState!.popUntil((route) => route.isFirst);
    await rig.run(const Duration(seconds: 1));
    expect(rig.once.once.value, isA<ViewOnceState$Closed>());
    expect(rig.once.spent, hasLength(1));
    expect(rig.once.device.guarded, isNull);
  });

  testWidgets('it closes when the controller does', (tester) async {
    final rig = await _Rig.pump(tester);
    rig.once.once.close();
    await rig.run(const Duration(seconds: 1));
    expect(find.byType(MediaViewer), findsNothing);
    expect(rig.once.once.value, isA<ViewOnceState$Closed>());
  });

  testWidgets('web: the host hears why it does not open', (tester) async {
    final rig = await _Rig.pump(tester, platform: SoundPlatform.web);
    expect(rig.refused, [ViewOnceRefusal.elsewhereOnly]);
    expect(find.byType(MediaViewer), findsNothing);
  });
}

class _SelfFading extends StatefulWidget {
  const _SelfFading();

  @override
  State<_SelfFading> createState() => _SelfFadingState();
}

class _SelfFadingState extends State<_SelfFading> {
  MediaCoverFade? _fade;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fade?.leave();
    _fade = MediaCoverFade.maybeOf(context)?..take();
    expect(_fade?.opacity.value, 0.75);
  }

  @override
  void deactivate() {
    _fade?.leave();
    _fade = null;
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Color(0xFF123456));
}
