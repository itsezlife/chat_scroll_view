/// An app with a floating round video over it, for the skin's tests.
library;

import 'package:chat_ui/src/floating/floating_media_controller.dart';
import 'package:chat_ui/src/floating/floating_media_policy.dart';
import 'package:chat_ui/src/floating/skin/floating_media_areas.dart';
import 'package:chat_ui/src/floating/skin/floating_media_host.dart';
import 'package:chat_ui/src/floating/skin/floating_round.dart';
import 'package:chat_ui/src/floating/skin/floating_round_parts.dart';
import 'package:chat_ui/src/floating/skin/floating_round_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart' show MediaRowPictures;
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import '../../player/player_bar_rig.dart';

/// The float over a window of 400 by 800 with bars of 40 and 20, and a fake
/// player.
final class FloatingRoundRig {
  FloatingRoundRig._(this.tester, this.platform, FloatingMediaPolicy? policy)
    : policy = policy ?? FloatingMediaPolicy.of(platform);

  static const Size window = Size(400, 800);

  static final PlaybackItem item = PlayerBarRig.round('a');

  static const PlayerState picture = PlayerState(
    textureId: 4,
    videoSize: Size(240, 240),
    firstFrameRendered: true,
  );

  final WidgetTester tester;
  final SoundPlatform platform;
  final FloatingMediaPolicy policy;
  final FakeSharedPlayer player = FakeSharedPlayer(
    policy: SharedPlayerPolicy.$Android,
  );
  final MediaRowPictures rows = MediaRowPictures();
  final ValueNotifier<bool> recording = ValueNotifier(false);
  final FloatingMediaAreas areas = FloatingMediaAreas();
  final GlobalKey<NavigatorState> navigator = GlobalKey();
  final List<PlaybackItem> revealed = [];
  final Object row = Object();
  int appTaps = 0;

  late final FloatingMediaController float = FloatingMediaController(
    player: player,
    rows: rows,
    policy: policy,
    recording: recording,
    itemOf: (item) => MediaItemId(item.key.id),
  )..addRevealListener(revealed.add);

  static Future<FloatingRoundRig> pump(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.android,
    FloatingMediaPolicy? policy,
    FloatingRoundStyle? style,
    FloatingRoundParts parts = const FloatingRoundParts(),
    Widget? home,
    bool plays = true,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    Widget Function(Widget child)? around,
  }) async {
    tester.view
      ..physicalSize = window
      ..devicePixelRatio = 1
      ..viewPadding = const FakeViewPadding(top: 40, bottom: 20)
      ..padding = const FakeViewPadding(top: 40, bottom: 20);
    addTearDown(tester.view.reset);
    final rig = FloatingRoundRig._(tester, platform, policy);
    addTearDown(rig.float.dispose);
    await rig.build(
      style: style,
      parts: parts,
      home: home,
      speed: speed,
      around: around,
    );
    if (plays) await rig.play();
    return rig;
  }

  Future<void> build({
    FloatingRoundStyle? style,
    FloatingRoundParts parts = const FloatingRoundParts(),
    Widget? home,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    Widget Function(Widget child)? around,
  }) => tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigator,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final app = ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: ChromeThemeScope.data(
            data: ChromeThemeData.fromPalette(const ChromePalette.light()),
            child: ChromeMotionScope(
              speed: speed,
              child: FloatingMediaHost(
                floats: [
                  FloatingRound(
                    controller: float,
                    style: style ?? FloatingRoundStyle.of(platform),
                    parts: parts,
                    areas: areas,
                  ),
                ],
                child: child!,
              ),
            ),
          ),
        );
        return around?.call(app) ?? app;
      },
      home:
          home ??
          GestureDetector(
            onTap: () => appTaps++,
            child: const ColoredBox(color: Color(0xFFEEEEEE)),
          ),
    ),
  );

  /// Plays [item] with no row to show it, until the float comes.
  Future<void> play([PlaybackItem? other]) async {
    player.voice.picture.value = picture;
    player.play(other ?? item);
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  /// Runs the frames of [ms], one a 60 Hz screen shows after the other.
  Future<void> run(int ms) async {
    for (var at = 0; at < ms; at += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  void rowShows({required bool shows, Rect? rect}) =>
      rows.report(row, MediaItemId(item.key.id), shows: shows, rect: rect);

  static const Key circleKey = ValueKey('floating-round');

  Finder get circle => find.byKey(circleKey);
  bool get isThere => circle.evaluate().isNotEmpty;

  /// The circle as it is seen: with its scale.
  Rect get rect => tester.getRect(circle);

  /// The opacity it is seen with.
  double get opacity => tester
      .widgetList<Opacity>(
        find.ancestor(of: circle, matching: find.byType(Opacity)),
      )
      .fold(1, (all, one) => all * one.opacity);
}
