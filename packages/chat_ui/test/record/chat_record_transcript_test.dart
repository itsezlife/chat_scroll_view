/// R-69, R-70: the words of a recording over its row, and sent in its place.
///
/// **Seam:** the stock control over a session that writes down.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'chat_record_skin_rig.dart';

SpokenText _said(int count) => SpokenText([
  for (var i = 0; i < count; i++)
    SpokenWord(
      i == 0 ? 'word0' : ' word$i',
      start: Duration(seconds: i),
      end: Duration(seconds: i + 1),
    ),
]);

/// The colour on the screen at [place].
Future<Color> _pixel(WidgetTester tester, Offset place) async {
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final data = await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & const Size(384, 500));
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!;
  });
  final at = (place.dy.round() * 384 + place.dx.round()) * 4;
  return Color.fromARGB(
    data!.getUint8(at + 3),
    data.getUint8(at),
    data.getUint8(at + 1),
    data.getUint8(at + 2),
  );
}

Matcher _close(Color color) => predicate<Color>(
  (it) =>
      (it.r - color.r).abs() < 0.12 &&
      (it.g - color.g).abs() < 0.12 &&
      (it.b - color.b).abs() < 0.12,
  'about $color',
);

void main() {
  final field = find.byType(ChatRecordTranscript);
  final send = find.byKey(ChatRecordTranscript.sendKey);
  final box = find.byKey(ChatRecordTranscript.fieldKey);
  // The words are painted; a screen reader has them whole.
  Finder words(String text) => find.descendant(
    of: field,
    matching: find.byWidgetPredicate(
      (it) => switch (it) {
        Semantics(:final properties) => properties.label == text,
        Text(data: final note) => note == text,
        _ => false,
      },
    ),
  );

  late FakeRecordTextSink sink;

  Future<SkinRig> pump(
    WidgetTester tester, {
    RecordSpeechAccess access = RecordSpeechAccess.besideVoice,
    TextDirection direction = TextDirection.ltr,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    ChromeStrings? strings,
    ChatRecordStyle style = ChatRecordStyle.android,
  }) {
    sink = FakeRecordTextSink();
    return SkinRig.pump(
      tester,
      direction: direction,
      speed: speed,
      strings: strings,
      style: style,
      speech: RecordSpeech(
        recogniser: FakeRecordRecogniser(),
        sink: sink,
        accessFor: (_) => access,
      ),
    );
  }

  testWidgets('a locked recording shows its words as they are said, over the '
      'row and beside the pill', (tester) async {
    final rig = await pump(tester);
    final press = await rig.hold();
    expect(words('Listening…'), findsNothing);
    await rig.slide(press, const Offset(0, -80));
    await press.up();
    await rig.run(const Duration(milliseconds: 700));
    expect(words('Listening…'), findsOneWidget);
    final empty = tester.getRect(box);
    expect(empty.height, 44);

    rig.session.hear(_said(2));
    await rig.run(const Duration(milliseconds: 400));
    expect(words('Listening…'), findsNothing);
    expect(words('word0 word1'), findsOneWidget);
    expectChromeText(tester, within: field);
    final place = tester.getRect(box);
    final row = tester.getRect(find.byType(ChatRecordRow));
    expect(place.bottom, moreOrLessEquals(row.top - 8, epsilon: 0.5));
    expect(place.left, moreOrLessEquals(row.left, epsilon: 0.5));
    expect(place.right, lessThan(rig.middle.dx - 18));
    expect(send.hitTestable(), findsNothing);

    rig.session.hear(_said(12));
    await rig.run(const Duration(milliseconds: 700));
    final grown = tester.getRect(box);
    expect(grown.height, greaterThan(60));
    expect(grown.bottom, moreOrLessEquals(place.bottom, epsilon: 0.5));
    rig.stop();
  });

  testWidgets('a new word comes in the colour of the button and settles, and '
      'the one before stays as it is', (tester) async {
    final rig = await pump(tester);
    await rig.lock();
    rig.session.hear(_said(2));
    await rig.run(const Duration(milliseconds: 2000));
    final tokens = ChromeThemeScope.recordOf(tester.element(field));
    // Each letter of the test font is a full square, 16 wide.
    final place = tester.getTopLeft(box);
    Future<Color> at(int letter) =>
        _pixel(tester, place + Offset(14 + 16 * letter + 8, 22));
    expect(await at(1), _close(tokens.time));
    expect(await at(8), _close(tokens.time));
    rig.session.hear(_said(3));
    await rig.run(const Duration(milliseconds: 420));
    expect(await at(1), _close(tokens.time));
    expect(await at(13), _close(tokens.button));
    await rig.run(const Duration(milliseconds: 1600));
    expect(await at(13), _close(tokens.time));
    rig.stop();
  });

  testWidgets('more than six lines scroll, the last in sight', (tester) async {
    final rig = await pump(tester);
    await rig.lock();
    rig.session.hear(_said(80));
    await rig.run(const Duration(milliseconds: 700));
    final place = tester.getRect(box);
    expect(place.height, inInclusiveRange(100, 170));
    Finder last() => words(_said(80).text);
    expect(last(), findsOneWidget);
    final held = tester.getSize(box).height;
    await tester.drag(box, const Offset(0, 60));
    await rig.run(const Duration(milliseconds: 100));
    rig.session.hear(_said(90));
    await rig.run(const Duration(milliseconds: 700));
    expect(tester.getSize(box).height, held);
    rig.stop();
  });

  testWidgets('the words of the take that waits go in place of the voice, a '
      'burst of taps once', (tester) async {
    final rig = await pump(tester);
    await rig.lock();
    rig.session.hear(_said(3));
    await rig.run(const Duration(milliseconds: 100));
    rig.record.tap(RecordButton.pause);
    await rig.run(const Duration(milliseconds: 900));
    expect(rig.take, isNotNull);
    expect(words('word0 word1 word2'), findsOneWidget);
    expect(find.bySemanticsLabel('Send as text'), findsOneWidget);
    expect(send.hitTestable(), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.tap(send, warnIfMissed: false);
    }
    await rig.run(const Duration(milliseconds: 1500));
    expect(sink.sent, [('chat', 'word0 word1 word2')]);
    expect(rig.sent, isEmpty);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    expect(words('word0 word1 word2'), findsNothing);
    rig.stop();
  });

  testWidgets('a held handle marks the words it takes away, let go they are '
      'gone', (tester) async {
    final rig = await pump(tester);
    await rig.lock();
    rig.session.record(const Duration(seconds: 9));
    rig.session.hear(_said(9));
    await rig.run(const Duration(milliseconds: 100));
    rig.record.tap(RecordButton.pause);
    await rig.run(const Duration(milliseconds: 900));
    final strip = tester.getRect(find.byType(ChatRecordTrimStrip));
    final all = _said(9).text;
    expect(words(all), findsOneWidget);

    final finger = await tester.startGesture(
      Offset(strip.right - 6, strip.center.dy),
    );
    await finger.moveBy(Offset(-strip.width / 2, 0));
    await rig.run(const Duration(milliseconds: 50));
    expect(words(all), findsOneWidget);
    final held = rig.skin.transcript.value!;
    expect(held.words.words.where(held.isMarked), isNotEmpty);

    await finger.up();
    await rig.run(const Duration(milliseconds: 50));
    expect(rig.skin.transcript.value!.kept, isNull);
    expect(words(all), findsNothing);
    expect(words(rig.skin.transcript.value!.words.text), findsOneWidget);
    rig.stop();
  });

  testWidgets('a dictation shows its words too; the record button sends them', (
    tester,
  ) async {
    final rig = await pump(tester, access: RecordSpeechAccess.insteadOfVoice);
    rig.record.activate();
    await rig.run(const Duration(milliseconds: 500));
    rig.session.hear(_said(2));
    await rig.run(const Duration(milliseconds: 400));
    expect(words('word0 word1'), findsOneWidget);
    expect(send.hitTestable(), findsNothing);
    rig.record.activate();
    await rig.run(const Duration(milliseconds: 1500));
    expect(sink.sent, [('chat', 'word0 word1')]);
    expect(words('word0 word1'), findsNothing);
    rig.stop();
  });

  testWidgets('right to left it is on the other side, and an instant speed '
      'has no motion', (tester) async {
    final rig = await pump(
      tester,
      direction: TextDirection.rtl,
      speed: ChromeMotionSpeed.instant,
      strings: ChromeStringsPresets.russian,
    );
    rig.record.activate();
    await tester.pump();
    await tester.pump();
    rig.session.hear(_said(2));
    await tester.pump();
    await tester.pump();
    final row = tester.getRect(find.byType(ChatRecordRow));
    final place = tester.getRect(box);
    expect(place.right, moreOrLessEquals(row.right, epsilon: 0.5));
    expect(place.left, greaterThan(rig.middle.dx + 18));
    expect(words('word0 word1'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('without a recogniser there is none', (tester) async {
    final rig = await SkinRig.pump(tester);
    await rig.lock();
    expect(rig.skin.transcript.value, isNull);
    expect(tester.getSize(field).height, 0);
    rig.stop();
  });
}
