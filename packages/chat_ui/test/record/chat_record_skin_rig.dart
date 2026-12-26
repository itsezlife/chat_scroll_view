/// A composer with nothing but the record control in it, for the skin's
/// tests.
library;

import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart';

/// A control, its session and its skin on a page as wide as a phone.
final class SkinRig {
  SkinRig._(this.tester, this.session, this.record, this.skin, this.sent);

  /// Pumps the page. The composer's button is 44 at the end of a row of 44.
  static Future<SkinRig> pump(
    WidgetTester tester, {
    ChatRecordStyle style = ChatRecordStyle.android,
    ChatRecordPolicy policy = ChatRecordPolicy.android,
    ChromeThemeData? theme,
    ChromeStrings? strings,
    TextDirection direction = TextDirection.ltr,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    Size size = const Size(384, 500),
    double pixelRatio = 1,
    ChatRecordPartBuilder? circleBuilder,
    ChatRecordPartBuilder? lockBuilder,
    ChatRecordPartBuilder? cancelBuilder,
    ChatRecordPartBuilder? dotBuilder,
    ChatRecordPartBuilder? timeBuilder,
    ChatRecordPartBuilder? hintBuilder,
    ChatRecordPartBuilder? rowCancelBuilder,
  }) async {
    tester.view
      ..physicalSize = size * pixelRatio
      ..devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
    final start = tester.binding.clock.now();
    final sent = <Object>[];
    final desk = ChatRecordDesk(
      onTake: (ownerKey, take) async {
        sent.add(ownerKey);
        return true;
      },
    );
    final session = FakeRecordSession(rules: desk.rules, sender: desk);
    final record = ChatRecordController(
      session: session,
      desk: desk,
      ownerKey: 'chat',
      policy: policy,
      confirm: (question) async => true,
      clock: () => tester.binding.clock.now().difference(start),
    );
    final skin = ChatRecordSkin(
      record: record,
      vsync: const TestVSync(),
      style: style,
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
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(7),
                        child: Row(
                          children: [
                            Expanded(
                              child: ValueListenableBuilder(
                                valueListenable: skin.panel,
                                builder: (context, panel, _) => switch (panel) {
                                  ChatRecordPanel.recording => ChatRecordRow(
                                    skin: skin,
                                    dotBuilder: dotBuilder,
                                    timeBuilder: timeBuilder,
                                    hintBuilder: hintBuilder,
                                    cancelBuilder: rowCancelBuilder,
                                  ),
                                  _ => Row(
                                    children: [
                                      ChatRecordLeading(
                                        skin: skin,
                                        child: const SizedBox.square(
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
                              cancelBuilder: cancelBuilder,
                              child: RigButton(onPointer: record.onPointer),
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

  /// Holds and slides up until it is locked and settled.
  Future<void> lock() async {
    final press = await hold();
    await slide(press, const Offset(0, -80));
    await run(const Duration(milliseconds: 100));
    await press.up();
    await run(const Duration(milliseconds: 700));
  }
}

/// The composer's button for a raw action.
class RigButton extends StatelessWidget {
  const RigButton({required this.onPointer, super.key});

  final ValueChanged<PointerEvent> onPointer;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: 'Record',
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: onPointer,
      onPointerMove: onPointer,
      onPointerUp: onPointer,
      onPointerCancel: onPointer,
      child: const SizedBox.square(
        dimension: 44,
        child: Center(child: ChromeIcon(ChromeIconId.voice, size: 24)),
      ),
    ),
  );
}
