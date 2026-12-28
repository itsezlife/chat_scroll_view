/// A chat with nothing but a composer in it, for the tests of the picture a
/// round video is recorded in.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'chat_record_skin_rig.dart' show RigButton;

/// The control with the picture over the chat.
final class RoundRig {
  RoundRig._(
    this.tester,
    this.session,
    this.record,
    this.skin,
    this.round,
    this.taps,
    this.lights,
  );

  /// Pumps the page: 384 wide, the composer 58 high at its bottom.
  static Future<RoundRig> pump(
    WidgetTester tester, {
    ChatRecordStyle style = ChatRecordStyle.android,
    ChatRecordPolicy policy = ChatRecordPolicy.android,
    RecordSkinPolicy hints = RecordSkinPolicies.android,
    Set<RecordKind> kinds = const {RecordKind.voice, RecordKind.round},
    RecordKind kind = RecordKind.round,
    ChromePalette palette = const ChromePalette.light(),
    ChromeThemeData? theme,
    TextDirection direction = TextDirection.ltr,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    Size size = const Size(384, 700),
    double pixelRatio = 1,
    RecordCamera camera = const RecordCamera(canSwitch: true, hasFlash: true),
    Duration? longest = const Duration(minutes: 1),
    FutureOr<bool> Function()? onTake,
    ChatRecordPartBuilder? kindHintBuilder,
    ChatRecordRoundPartBuilder? pictureBuilder,
    ChatRecordRoundPartBuilder? placeholderBuilder,
    ChatRecordRoundPartBuilder? coverBuilder,
    ChatRecordRoundPartBuilder? ringBuilder,
    ChatRecordRoundPartBuilder? veilBuilder,
    ChatRecordRoundPartBuilder? cameraBuilder,
    ChatRecordRoundPartBuilder? arrivalBuilder,
    ChatRecordTrimFrameBuilder? frameBuilder,
    WidgetBuilder? deleteBuilder,
    bool canTrim = true,
    Widget Function(ChatRecordRoundSkin round)? chatRows,
    Future<bool> Function(ChatRecordQuestion question)? confirm,
    int Function(RecordHint hint)? hintsShown,
    void Function(RecordHint hint, int times)? onHintShown,
  }) async {
    tester.view
      ..physicalSize = size * pixelRatio
      ..devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
    final start = tester.binding.clock.now();
    final desk = ChatRecordDesk(
      onTake: (ownerKey, take) async => await onTake?.call() ?? true,
    );
    final session = FakeRecordSession(
      rules: desk.rules,
      sender: desk,
      skin: hints,
      trimRules: canTrim ? RecordTrimRules.android : null,
      camera: camera,
      longest: {RecordKind.round: ?longest},
    );
    final record = ChatRecordController(
      session: session,
      desk: desk,
      ownerKey: 'chat',
      kinds: kinds,
      policy: policy,
      confirm: confirm ?? (question) async => true,
      clock: () => tester.binding.clock.now().difference(start),
      hintsShown: hintsShown,
      onHintShown: onHintShown,
    )..switchKind(kind);
    final skin = ChatRecordSkin(
      record: record,
      vsync: const TestVSync(),
      style: style,
    );
    final lights = <bool>[];
    final round = ChatRecordRoundSkin(
      skin: skin,
      vsync: const TestVSync(),
      onScreenLight: lights.add,
    );
    addTearDown(record.dispose);
    final taps = <String>[];
    final data = theme ?? ChromeThemeData.fromPalette(palette);
    await tester.pumpWidget(
      _Owner(
        key: UniqueKey(),
        onGone: () {
          round.dispose();
          skin.dispose();
        },
        child: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: ChromeThemeScope.data(
            data: data,
            child: ChromeMotionScope(
              speed: speed,
              child: WidgetsApp(
                color: const Color(0xFF000000),
                debugShowCheckedModeBanner: false,
                pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
                  settings: settings,
                  pageBuilder: (context, _, _) => builder(context),
                ),
                home: Directionality(
                  textDirection: direction,
                  child: ChromeTextRoot(
                    child: ChatRecordOutside(
                      controller: record,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          GestureDetector(
                            key: chat,
                            onTap: () => taps.add('chat'),
                            child: ColoredBox(color: data.palette.surface),
                          ),
                          if (chatRows != null) chatRows(round),
                          ChatRecordRound(
                            skin: round,
                            covered: 58,
                            pictureBuilder: pictureBuilder,
                            placeholderBuilder: placeholderBuilder,
                            coverBuilder: coverBuilder,
                            ringBuilder: ringBuilder,
                            veilBuilder: veilBuilder,
                            cameraBuilder: cameraBuilder,
                            arrivalBuilder: arrivalBuilder,
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.all(7),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: ValueListenableBuilder(
                                      valueListenable: skin.panel,
                                      builder: (context, panel, _) =>
                                          switch (panel) {
                                            ChatRecordPanel.recording =>
                                              ChatRecordRow(skin: skin),
                                            ChatRecordPanel.preview =>
                                              ChatRecordRoundPreview(
                                                skin: round,
                                                frameBuilder: frameBuilder,
                                                deleteBuilder: deleteBuilder,
                                              ),
                                            ChatRecordPanel.none => const Text(
                                              'Message',
                                            ),
                                          },
                                    ),
                                  ),
                                  ChatRecordButton(
                                    skin: skin,
                                    kindHintBuilder: kindHintBuilder,
                                    child: RigButton(record: record),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return RoundRig._(tester, session, record, skin, round, taps, lights)
      .._followCamera();
  }

  void _followCamera() {
    var before = const RecordCamera();
    session.phase.addListener(() {
      final now = camera;
      if (now == null) return;
      if (now.isSwitching && !before.isSwitching) switches++;
      if (now.isFlashOn != before.isFlashOn) flashes.add(now.isFlashOn);
      before = now;
    });
  }

  /// The chat behind it all.
  static const Key chat = ValueKey('chat');

  /// A front camera's picture.
  static const RecordPicture front = RecordPicture(
    textureId: 7,
    size: MediaDimensions(640, 480),
    quarterTurns: 1,
    isMirrored: true,
  );

  final WidgetTester tester;
  final FakeRecordSession session;
  final ChatRecordController record;
  final ChatRecordSkin skin;
  final ChatRecordRoundSkin round;

  /// How often the camera began to change.
  int switches = 0;

  /// What the light became.
  final List<bool> flashes = [];

  /// The session's camera; null while no round records.
  RecordCamera? get camera => switch (session.phase.value) {
    RecordPhase$RecordingHeld(:final recording) ||
    RecordPhase$RecordingLocked(:final recording) ||
    RecordPhase$Paused(:final recording) => recording.camera,
    _ => null,
  };

  /// When the screen became a light, and when it was none again.
  final List<bool> lights;

  /// What was tapped behind the control.
  final List<String> taps;

  Offset get middle => tester.getCenter(find.byType(RigButton));

  RecordRoundFrame get frame => round.frame;

  Future<void> run(int milliseconds) async {
    const step = Duration(milliseconds: 10);
    for (var at = 0; at < milliseconds; at += 10) {
      if (record.value.isRecording) session.record(step, level: 0);
      await tester.pump(step);
    }
  }

  /// Presses until it records; the camera is not there yet.
  Future<TestGesture> hold() async {
    final press = await tester.startGesture(middle);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    return press;
  }

  /// Records, locked, with the camera's picture there.
  Future<void> lock({int milliseconds = 2000}) async {
    record.activate();
    await tester.pump();
    await tester.pump();
    session.show(front);
    await run(milliseconds);
  }

  /// Stops into the preview.
  Future<void> preview({int milliseconds = 4000}) async {
    await lock(milliseconds: milliseconds);
    session.stopToPreview();
    await tester.pump();
    await run(700);
  }
}

/// What a host's page does with its skins when it goes.
class _Owner extends StatefulWidget {
  const _Owner({required this.onGone, required this.child, super.key});

  final VoidCallback onGone;
  final Widget child;

  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> {
  @override
  void dispose() {
    widget.onGone();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
