/// A composer with nothing but the record control in it, for the skin's
/// tests.
library;

import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

/// A control, its session and its skin on a page as wide as a phone.
final class SkinRig {
  SkinRig._(this.tester, this.session, this.record, this.skin, this.sent);

  /// Pumps the page. The composer's button is 44 at the end of a row of 44.
  static Future<SkinRig> pump(
    WidgetTester tester, {
    ChatRecordStyle style = ChatRecordStyle.android,
    ChatRecordForms? forms,
    ChatRecordPolicy policy = ChatRecordPolicy.android,
    ChromeInputClass input = ChromeInputClass.touch,
    Duration minimum = Duration.zero,
    ChromeThemeData? theme,
    ChromeStrings? strings,
    TextDirection direction = TextDirection.ltr,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    Size size = const Size(384, 500),
    double pixelRatio = 1,
    ChatRecordPartBuilder? circleBuilder,
    ChatRecordPartBuilder? lockBuilder,
    ChatRecordPartBuilder? leaveBuilder,
    ChatRecordPartBuilder? dotBuilder,
    ChatRecordPartBuilder? timeBuilder,
    ChatRecordPartBuilder? hintBuilder,
    ChatRecordPartBuilder? rowCancelBuilder,
    ChatRecordPartBuilder? pauseBuilder,
    ChatRecordPartBuilder? waveBuilder,
    ChatRecordPartBuilder? dropBuilder,
    ChatRecordPartBuilder? flightBuilder,
    Widget Function(ChatRecordSkin skin)? chat,
    Future<bool> Function(ChatRecordSkin skin)? onTake,
    ChatRecordPartBuilder? onceBuilder,
    ChatRecordPartBuilder? sideHintBuilder,
    ChromeMenuLook? kindMenuLook,
    ChatRecordKindEntries? kindMenuEntries,
    ChatRecordKindsPresenter? onOfferKinds,
    ChatRecordKeyMap? keys,
    ChatRecordPartBuilder? deleteBuilder,
    ChatRecordPartBuilder? stripBuilder,
    bool offersViewOnce = false,
    bool recordsOn = true,
    bool plays = true,
    RecordTrimRules? trimRules = RecordTrimRules.android,
    RecordSkinPolicy hints = const RecordSkinPolicy(),
    Future<bool> Function(ChatRecordQuestion question)? confirm,
    FakeRecordTakeStore? store,
    RecordSpeech? speech,
    VoidCallback? onSpeechSettings,
    ChatRecordPartBuilder? transcriptBuilder,
    double textScale = 1,
  }) async {
    if (textScale != 1) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    tester.view
      ..physicalSize = size * pixelRatio
      ..devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
    final start = tester.binding.clock.now();
    final sent = <Object>[];
    late final ChatRecordSkin skin;
    final desk = ChatRecordDesk(
      onTake: (ownerKey, take) async {
        sent.add(ownerKey);
        return await onTake?.call(skin) ?? true;
      },
      host: RecordRules(offersViewOnce: (ownerKey, kind) => offersViewOnce),
    );
    final session = FakeRecordSession(
      store: store,
      speech: speech,
      rules: desk.rules,
      sender: desk,
      skin: hints,
      trimRules: trimRules,
      plays: plays,
      minimum: minimum,
      recordsOn: recordsOn ? const {RecordKind.voice} : const <RecordKind>{},
    );
    final record = ChatRecordController(
      session: session,
      desk: desk,
      ownerKey: 'chat',
      policy: policy,
      confirm: confirm ?? (question) async => true,
      onSpeechSettings: onSpeechSettings,
      clock: () => tester.binding.clock.now().difference(start),
    );
    skin = ChatRecordSkin(
      record: record,
      vsync: const TestVSync(),
      style: style,
      forms: forms,
      random: math.Random(7),
    );
    addTearDown(record.dispose);
    addTearDown(skin.dispose);
    final data =
        theme ?? ChromeThemeData.fromPalette(const ChromePalette.light());
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: strings ?? ChromeStringsPresets.english,
        child: ChromeThemeScope.data(
          data: data,
          child: ChromeMotionScope(
            speed: speed,
            child: ChromeInputClassScope(
              initial: input,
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
                    child: ColoredBox(
                      color: data.palette.surface,
                      child: ChatRecordKeys(
                        controller: keys == null ? null : record,
                        keys: keys ?? const ChatRecordKeyMap({}),
                        child: ChatRecordOutside(
                          controller: record,
                          child: Stack(
                            children: [
                              if (chat != null)
                                Positioned.fill(child: chat(skin)),
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: ChatRecordInside(
                                  controller: record,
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
                                                    ChatRecordRow(
                                                      skin: skin,
                                                      dotBuilder: dotBuilder,
                                                      timeBuilder: timeBuilder,
                                                      hintBuilder: hintBuilder,
                                                      cancelBuilder:
                                                          rowCancelBuilder,
                                                      pauseBuilder:
                                                          pauseBuilder,
                                                      waveBuilder: waveBuilder,
                                                    ),
                                                  ChatRecordPanel.preview =>
                                                    ChatRecordPreview(
                                                      skin: skin,
                                                      deleteBuilder:
                                                          deleteBuilder,
                                                      stripBuilder:
                                                          stripBuilder,
                                                    ),
                                                  _ => Row(
                                                    children: [
                                                      ChatRecordLeading(
                                                        skin: skin,
                                                        child:
                                                            const SizedBox.square(
                                                              key: leading,
                                                              dimension: 44,
                                                            ),
                                                      ),
                                                      ChatRecordField(
                                                        skin: skin,
                                                        child: const Text(
                                                          'Message',
                                                          key: field,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                },
                                          ),
                                        ),
                                        ChatRecordButton(
                                          skin: skin,
                                          circleBuilder: circleBuilder,
                                          lockBuilder: lockBuilder,
                                          leaveBuilder: leaveBuilder,
                                          transcriptBuilder: transcriptBuilder,
                                          dropBuilder: dropBuilder,
                                          flightBuilder: flightBuilder,
                                          onceBuilder: onceBuilder,
                                          kindMenuLook: kindMenuLook,
                                          kindMenuEntries: kindMenuEntries,
                                          onOfferKinds: onOfferKinds,
                                          sideHintBuilder: sideHintBuilder,
                                          child: RigButton(record: record),
                                        ),
                                      ],
                                    ),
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
        ),
      ),
    );
    return SkinRig._(tester, session, record, skin, sent);
  }

  /// The composer's text, there while nothing is recorded.
  static const Key field = ValueKey('field');

  /// The composer's first button.
  static const Key leading = ValueKey('leading');

  final WidgetTester tester;
  final FakeRecordSession session;
  final ChatRecordController record;
  final ChatRecordSkin skin;

  /// The chats a take was sent to.
  final List<Object> sent;

  /// The middle of the composer's button.
  Offset get middle => tester.getCenter(find.byType(RigButton));

  /// Pumps [time] in frames of 16 ms, the voice at [level].
  Future<void> run(Duration time, {double level = 0}) async {
    const frame = Duration(milliseconds: 16);
    for (var at = Duration.zero; at < time; at += frame) {
      if (record.value.isRecording) session.record(frame, level: level);
      await tester.pump(frame);
    }
  }

  /// Presses the button until it records and the control is there.
  Future<TestGesture> hold() async {
    final press = await tester.startGesture(middle);
    await tester.pump(const Duration(milliseconds: 200));
    await run(const Duration(milliseconds: 400));
    return press;
  }

  /// Moves [press] by [way] as a finger does: a little with every frame.
  Future<void> slide(TestGesture press, Offset way) async {
    const steps = 8;
    for (var i = 0; i < steps; i++) {
      await press.moveBy(way / steps.toDouble());
      await run(const Duration(milliseconds: 16));
    }
  }

  /// Clicks the button with the mouse, its [buttons] down for no time.
  Future<void> click({int buttons = kPrimaryButton}) async {
    await tester.tapAt(middle, buttons: buttons, kind: PointerDeviceKind.mouse);
    await tester.pump();
    await tester.pump();
  }

  /// Presses the button with the mouse until it records.
  Future<TestGesture> holdMouse() async {
    final press = await tester.startGesture(
      middle,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 130));
    await run(const Duration(milliseconds: 300));
    return press;
  }

  /// The take in the preview; null while there is none.
  RecordedTake? get take => switch (record.value.phase) {
    RecordPhase$Preview(:final take) => take,
    _ => null,
  };

  /// What is heard of it.
  RecordPlayback? get playback => switch (record.value.phase) {
    RecordPhase$Preview(:final playback) => playback,
    _ => null,
  };

  /// Records [time] at levels that differ, and pauses it with the pill.
  Future<void> preview({
    Duration time = const Duration(seconds: 11),
    bool settles = true,
  }) async {
    await lock();
    const step = Duration(milliseconds: 100);
    final locked = skin.elapsed;
    for (var at = locked; at < time; at += step) {
      final phase = at.inMilliseconds / 700;
      session.record(
        time - at < step ? time - at : step,
        level: (math.sin(phase) * math.sin(phase * 3)).abs(),
      );
    }
    await tester.pump();
    await tester.tapAt(middle + const Offset(0, -78));
    await tester.pump();
    await tester.pump();
    if (settles) await run(const Duration(milliseconds: 900));
  }

  /// Stops all motion, for a test that ends in the middle of one.
  void stop() => skin
    ..hideSideHint()
    ..speed = ChromeMotionSpeed.instant;

  /// Holds and slides up until it is locked and settled.
  Future<void> lock() async {
    final press = await hold();
    await slide(press, const Offset(0, -80));
    await run(const Duration(milliseconds: 100));
    await press.up();
    await run(const Duration(milliseconds: 700));
  }
}

/// The composer's button for a raw action: the kind, and the send button
/// while a take waits.
class RigButton extends StatelessWidget {
  const RigButton({required this.record, super.key});

  final ChatRecordController record;

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.recordOf(context);
    return Semantics(
      container: true,
      button: true,
      label: 'Record',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: record.onPointer,
        onPointerMove: record.onPointer,
        onPointerUp: record.onPointer,
        onPointerCancel: record.onPointer,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: ListenableBuilder(
              listenable: record,
              builder: (context, _) =>
                  record.value.panel == ChatRecordPanel.preview
                  ? SizedBox.square(
                      dimension: 38,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: tokens.button,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: ChromeIcon(
                            ChromeIconId.send,
                            size: 24,
                            color: tokens.onButton,
                          ),
                        ),
                      ),
                    )
                  : const ChromeIcon(ChromeIconId.voice, size: 24),
            ),
          ),
        ),
      ),
    );
  }
}
