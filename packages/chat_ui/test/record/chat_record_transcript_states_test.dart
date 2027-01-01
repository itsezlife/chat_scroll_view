/// The field of a recording's words in every state of what writes them down:
/// what it says, what can be done over it, and that the recording goes on.
///
/// **Seam:** the stock control over a session that writes down.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'chat_record_skin_rig.dart';

const _english = SpokenLanguage('en');
const _german = SpokenLanguage('de');
const _words = SpokenText([
  SpokenWord('one', start: Duration.zero, end: Duration(seconds: 1)),
  SpokenWord(' two', start: Duration(seconds: 1), end: Duration(seconds: 2)),
]);
const _broke = LiveSpeechStage.failed(SpeechFailure.languageUnknown());
const _needsGerman = LiveSpeechStage.needsModel(_german);

Finder _action(RecordTranscriptAction action) =>
    find.byKey(ChatRecordTranscriptActions.keyOf(action));

Finder _says(String text) => find.descendant(
  of: find.byType(ChatRecordTranscript),
  matching: find.byWidgetPredicate(
    (it) => switch (it) {
      Text(data: final note) => note == text,
      Semantics(:final properties) => properties.label == text,
      _ => false,
    },
  ),
);

void main() {
  final box = find.byKey(ChatRecordTranscript.fieldKey);
  final send = find.byKey(ChatRecordTranscript.sendKey);
  late FakeRecordTextSink sink;
  late int settings;

  Future<SkinRig> pump(
    WidgetTester tester, {
    ChatRecordPolicy policy = ChatRecordPolicy.android,
    RecordSpeechAccess access = RecordSpeechAccess.besideVoice,
    ChromeStrings? strings,
    ChromeThemeData? theme,
    TextDirection direction = TextDirection.ltr,
    Size size = const Size(384, 500),
    double textScale = 1,
    ChatRecordPartBuilder? transcriptBuilder,
  }) {
    sink = FakeRecordTextSink();
    settings = 0;
    return SkinRig.pump(
      tester,
      policy: policy,
      strings: strings,
      theme: theme,
      direction: direction,
      size: size,
      textScale: textScale,
      transcriptBuilder: transcriptBuilder,
      onSpeechSettings: () => settings++,
      speech: RecordSpeech(
        recogniser: FakeRecordRecogniser(),
        sink: sink,
        accessFor: (_) => access,
        languagesFor: (_) => const [_english, _german],
      ),
    );
  }

  Future<void> stage(SkinRig rig, LiveSpeechStage stage) async {
    rig.session.tellSpeech((speech) => speech.copyWith(stage: stage));
    await rig.run(const Duration(milliseconds: 700));
  }

  LiveSpeech? speechOf(SkinRig rig) => switch (rig.record.value.phase) {
    RecordPhase$RecordingLocked(:final recording) => recording.speech,
    RecordPhase$Finishing(:final speech) => speech,
    _ => null,
  };

  group('it says', () {
    for (final (what, stage_, text) in [
      (
        'how many megabytes of a model are here',
        const LiveSpeechStage.downloading(
          SpeechDownload(received: 12900000, total: 30100000),
        ),
        'Downloading the speech model… 12 / 31 MB',
      ),
      ('what is missing', _needsGerman, 'German is not on this device yet'),
      (
        'that it listens while it loads',
        const LiveSpeechStage.loading(),
        'Listening…',
      ),
      (
        'that nothing was said',
        const LiveSpeechStage.done(),
        'No text recognized',
      ),
      ('why there are none', _broke, null),
    ]) {
      testWidgets(what, (tester) async {
        final rig = await pump(tester);
        await rig.lock();
        await stage(rig, stage_);
        final words =
            text ??
            ChromeStringsPresets.english.record!.speech!.languageUnknown;
        expect(_says(words), findsOneWidget);
        expectChromeText(tester, within: find.byType(ChatRecordTranscript));
        expect(rig.record.value.isRecording, isTrue);
        rig.stop();
      });
    }

    testWidgets('the share of a download where the platform does', (
      tester,
    ) async {
      final rig = await pump(tester, policy: ChatRecordPolicy.ios);
      await rig.lock();
      await stage(
        rig,
        const LiveSpeechStage.downloading(
          SpeechDownload(received: 12900000, total: 30000000),
        ),
      );
      expect(_says('Downloading the speech model… 43%'), findsOneWidget);
      rig.stop();
    });
  });

  testWidgets('a long note gets smaller and keeps its end', (tester) async {
    final rig = await pump(tester);
    await rig.lock();
    await stage(
      rig,
      const LiveSpeechStage.downloading(
        SpeechDownload(received: 12000000, total: 30000000),
      ),
    );
    final note = find.descendant(
      of: box,
      matching: find.byType(ChromeRollingText),
    );
    expect(
      tester.getSize(note).width,
      greaterThan(tester.getSize(box).width),
      reason: 'laid out whole',
    );
    final shown = tester.getRect(note);
    expect(shown.right, lessThanOrEqualTo(tester.getRect(box).right));
    rig.stop();
  });

  testWidgets('a recogniser that gives up takes only its field away: the '
      'recording goes on, waits and is sent', (tester) async {
    final rig = await pump(tester, policy: ChatRecordPolicy.ios);
    await rig.lock();
    await rig.run(const Duration(milliseconds: 500));
    expect(box, findsOneWidget);
    await stage(rig, _broke);
    expect(box, findsNothing);
    expect(rig.record.value.isRecording, isTrue);
    rig.record.tap(RecordButton.pause);
    await rig.run(const Duration(milliseconds: 900));
    expect(rig.take, isNotNull);
    rig.record.activate();
    await rig.run(const Duration(milliseconds: 1500));
    expect(rig.sent, ['chat']);
    rig.stop();
  });

  testWidgets('a model that waits to be asked for is fetched by one button, '
      'tapped many times', (tester) async {
    final rig = await pump(tester);
    await rig.lock();
    await stage(rig, _needsGerman);
    final fetch = _action(RecordTranscriptAction.fetchModel);
    expect(find.bySemanticsLabel('Download German'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.tap(fetch);
    }
    expect(speechOf(rig)!.language, _german);
    expect(speechOf(rig)!.isLanguagePicked, isTrue);
    rig.stop();
  });

  group('the language', () {
    testWidgets('is being detected until it is heard, and then named', (
      tester,
    ) async {
      final rig = await pump(tester);
      await rig.lock();
      await rig.run(const Duration(milliseconds: 600));
      final chip = _action(RecordTranscriptAction.language);
      expect(
        find.descendant(of: chip, matching: find.text('Detecting…')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Language: detecting'), findsOneWidget);
      final wide = tester.getSize(chip).width;
      rig.session.tellSpeech((it) => it.copyWith(language: () => _german));
      await rig.run(const Duration(milliseconds: 900));
      expect(
        find.descendant(of: chip, matching: find.text('German')),
        findsOneWidget,
      );
      expect(tester.getSize(chip).width, lessThan(wide));
      rig.stop();
    });

    testWidgets('is picked from one menu, however often the chip is tapped', (
      tester,
    ) async {
      final rig = await pump(tester);
      await rig.lock();
      await rig.run(const Duration(milliseconds: 600));
      for (var i = 0; i < 3; i++) {
        await tester.tap(
          _action(RecordTranscriptAction.language),
          warnIfMissed: false,
        );
      }
      await rig.run(const Duration(milliseconds: 500));
      for (final row in [
        'Detect automatically',
        'English',
        'German',
        'Speech settings',
      ]) {
        expect(find.text(row), findsOneWidget, reason: row);
      }
      expectChromeText(tester);
      await tester.tap(find.text('German'));
      await rig.run(const Duration(milliseconds: 600));
      expect(speechOf(rig)!.language, _german);
      expect(find.text('Detect automatically'), findsNothing);
      rig.stop();
    });

    testWidgets('has no menu left once the recording is paused', (
      tester,
    ) async {
      final rig = await pump(tester);
      await rig.lock();
      await rig.run(const Duration(milliseconds: 600));
      await tester.tap(_action(RecordTranscriptAction.language));
      await rig.run(const Duration(milliseconds: 400));
      rig.record.tap(RecordButton.pause);
      await rig.run(const Duration(milliseconds: 900));
      expect(find.text('Detect automatically'), findsNothing);
      rig.stop();
    });

    testWidgets('is behind a hold on the field where nothing names it', (
      tester,
    ) async {
      final rig = await pump(tester, policy: ChatRecordPolicy.ios);
      await rig.lock();
      await rig.run(const Duration(milliseconds: 600));
      expect(_action(RecordTranscriptAction.language), findsNothing);
      final press = await tester.startGesture(tester.getCenter(box));
      await rig.run(const Duration(milliseconds: 900));
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Detect automatically'), findsNothing);
      await press.up();
      await rig.run(const Duration(milliseconds: 200));
      await tester.tap(find.text('German'));
      await rig.run(const Duration(milliseconds: 500));
      expect(speechOf(rig)!.language, _german);
      rig.stop();
    });
  });

  testWidgets('the settings open once in a burst, the recording paused', (
    tester,
  ) async {
    final rig = await pump(tester);
    await rig.lock();
    await rig.run(const Duration(milliseconds: 600));
    for (var i = 0; i < 4; i++) {
      await tester.tap(
        _action(RecordTranscriptAction.settings),
        warnIfMissed: false,
      );
    }
    await rig.run(const Duration(milliseconds: 900));
    expect(settings, 1);
    expect(rig.take, isNotNull);
    rig.stop();
  });

  testWidgets('the words go at once, a burst of taps once', (tester) async {
    final rig = await pump(tester);
    await rig.lock();
    await rig.run(const Duration(milliseconds: 400));
    expect(_action(RecordTranscriptAction.sendText), findsNothing);
    rig.session.hear(_words);
    await rig.run(const Duration(milliseconds: 500));
    for (var i = 0; i < 4; i++) {
      await tester.tap(
        _action(RecordTranscriptAction.sendText),
        warnIfMissed: false,
      );
    }
    await rig.run(const Duration(milliseconds: 1500));
    expect(sink.sent, [('chat', 'one two')]);
    expect(rig.sent, isEmpty);
    expect(box, findsNothing);
    rig.stop();
  });

  group('the last words', () {
    Future<SkinRig> waits(WidgetTester tester) async {
      final rig = await pump(tester);
      rig.session.holdsWords = true;
      await rig.lock();
      rig.session.hear(_words);
      await rig.run(const Duration(milliseconds: 100));
      rig.record.tap(RecordButton.pause);
      await rig.run(const Duration(milliseconds: 900));
      await tester.tap(send);
      await rig.run(const Duration(milliseconds: 600));
      expect(rig.record.value.phase, isA<RecordPhase$Finishing>());
      return rig;
    }

    testWidgets('are waited for with the take in its place', (tester) async {
      final rig = await waits(tester);
      expect(find.byType(ChatRecordPreview), findsOneWidget);
      expect(_says('one two'), findsOneWidget);
      await tester.tap(_action(RecordTranscriptAction.takeBack));
      await rig.run(const Duration(milliseconds: 600));
      expect(rig.take, isNotNull);
      expect(sink.sent, isEmpty);
      expect(send.hitTestable(), findsOneWidget);
      rig.stop();
    });

    testWidgets('bring their actions without a jump', (tester) async {
      final rig = await pump(tester);
      rig.session.holdsWords = true;
      await rig.lock();
      rig.session.hear(_words);
      await rig.run(const Duration(milliseconds: 100));
      rig.record.tap(RecordButton.pause);
      await rig.run(const Duration(milliseconds: 900));
      await tester.tap(send);
      await tester.pump();
      var before = double.infinity;
      for (var i = 0; i < 50; i++) {
        await rig.run(const Duration(milliseconds: 16));
        final cancel = _action(RecordTranscriptAction.takeBack);
        if (cancel.evaluate().isEmpty) continue;
        final left = tester.getTopLeft(cancel).dx;
        if (before.isFinite) expect(before - left, inInclusiveRange(0, 9));
        before = left;
      }
      expect(before, tester.getTopLeft(box).dx + 2);
      rig.stop();
    });

    testWidgets('are skipped, a burst of taps once', (tester) async {
      final rig = await waits(tester);
      for (var i = 0; i < 4; i++) {
        await tester.tap(
          _action(RecordTranscriptAction.skip),
          warnIfMissed: false,
        );
      }
      await rig.run(const Duration(milliseconds: 1500));
      expect(sink.sent, [('chat', 'one two')]);
      expect(box, findsNothing);
      rig.stop();
    });

    testWidgets('of a dictation are waited for over the composer', (
      tester,
    ) async {
      final rig = await pump(tester, access: RecordSpeechAccess.insteadOfVoice);
      rig.session.holdsWords = true;
      rig.record.activate();
      await rig.run(const Duration(milliseconds: 500));
      rig.record.activate();
      await rig.run(const Duration(milliseconds: 900));
      expect(_says('Writing the last words…'), findsOneWidget);
      await tester.tap(_action(RecordTranscriptAction.takeBack));
      await rig.run(const Duration(milliseconds: 900));
      expect(box, findsNothing);
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
      rig.stop();
    });
  });

  group('a screen reader', () {
    bool isLive(WidgetTester tester, Finder at) => tester
        .widgetList<Semantics>(
          find.ancestor(of: at, matching: find.byType(Semantics)),
        )
        .any((it) => it.properties.liveRegion ?? false);

    testWidgets('has the whole text and is not told of each new word', (
      tester,
    ) async {
      final rig = await pump(tester);
      await rig.lock();
      rig.session.hear(_words);
      await rig.run(const Duration(milliseconds: 100));
      final words = find.bySemanticsLabel('one two');
      expect(words, findsOneWidget);
      expect(tester.getSemantics(words).flagsCollection.isLiveRegion, isFalse);
      rig.stop();
    });

    testWidgets('is told of what the user has to act on', (tester) async {
      final rig = await pump(tester);
      await rig.lock();
      await stage(rig, _needsGerman);
      expect(
        isLive(tester, find.text('German is not on this device yet')),
        isTrue,
      );
      rig.stop();
    });
  });

  for (final direction in TextDirection.values) {
    testWidgets('everything fits a narrow window in long words, large and '
        '${direction.name}', (tester) async {
      final rig = await pump(
        tester,
        size: const Size(320, 500),
        textScale: 2,
        direction: direction,
        strings: ChromeStringsPresets.russian,
        theme: ChromeThemeData.fromPalette(const ChromePalette.dark()),
      );
      await rig.lock();
      await stage(rig, _needsGerman);
      rig.session.hear(_words);
      await rig.run(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      final field = tester.getRect(box);
      for (final action in [
        RecordTranscriptAction.settings,
        RecordTranscriptAction.language,
        RecordTranscriptAction.sendText,
      ]) {
        final place = tester.getRect(_action(action));
        expect(place.left, greaterThanOrEqualTo(field.left));
        expect(place.right, lessThanOrEqualTo(field.right + 0.5));
      }
      rig.stop();
    });
  }

  testWidgets('a host draws an action, writes the menu and sets the policy', (
    tester,
  ) async {
    final rig = await pump(
      tester,
      policy: ChatRecordPolicy.android.copyWith(
        liveText: RecordLiveTextPolicy.android.copyWith(
          sendsWhileListening: false,
        ),
      ),
      transcriptBuilder: (context, skin) => ChatRecordTranscript(
        skin: skin,
        languageMenuEntries: (context, skin) => [
          ChromeMenuEntry.action(
            id: 'mine',
            label: 'Mine',
            onSelected: () => skin.record.pickLanguage(_english),
          ),
        ],
        actionBuilder: (context, skin, action, onTap) => switch (action) {
          RecordTranscriptAction.settings => GestureDetector(
            onTap: onTap,
            child: const Text('Gear', style: TextStyle(fontSize: 12)),
          ),
          _ => null,
        },
      ),
    );
    await rig.lock();
    rig.session.hear(_words);
    await rig.run(const Duration(milliseconds: 700));
    expect(_action(RecordTranscriptAction.sendText), findsNothing);
    await tester.tap(_action(RecordTranscriptAction.language));
    await rig.run(const Duration(milliseconds: 500));
    await tester.tap(find.text('Mine'));
    await rig.run(const Duration(milliseconds: 500));
    expect(speechOf(rig)!.language, _english);
    await tester.tap(find.text('Gear'));
    await rig.run(const Duration(milliseconds: 900));
    expect(settings, 1);
    rig.stop();
  });

  group('a field of the host', () {
    final mine = find.byKey(const ValueKey('mine'));

    testWidgets('is there until it says it has gone', (tester) async {
      final rig = await pump(
        tester,
        transcriptBuilder: (context, skin) => _SlowField(skin: skin),
      );
      await rig.lock();
      rig.session.hear(_words);
      await rig.run(const Duration(milliseconds: 700));
      expect(mine, findsOneWidget);
      rig.session.cancel();
      // Longer than everything else of the control takes to go.
      await rig.run(_SlowField.leave - const Duration(milliseconds: 200));
      expect(mine, findsOneWidget);
      await rig.run(const Duration(milliseconds: 400));
      expect(mine, findsNothing);
      rig.stop();
    });

    testWidgets('goes with the control when it says nothing', (tester) async {
      final rig = await pump(
        tester,
        transcriptBuilder: (context, skin) =>
            const SizedBox(key: ValueKey('mine'), height: 40),
      );
      await rig.lock();
      rig.session.hear(_words);
      await rig.run(const Duration(milliseconds: 700));
      expect(rig.skin.showsWords, isTrue);
      rig.session.cancel();
      await rig.run(const Duration(milliseconds: 20));
      expect(rig.skin.showsWords, isFalse);
      await rig.run(const Duration(seconds: 2));
      expect(mine, findsNothing);
      rig.stop();
    });
  });
}

/// A field that takes the words away in a time of its own.
class _SlowField extends StatefulWidget {
  const _SlowField({required this.skin});

  final ChatRecordSkin skin;

  static const Duration leave = Duration(seconds: 3);

  @override
  State<_SlowField> createState() => _SlowFieldState();
}

class _SlowFieldState extends State<_SlowField> {
  Timer? _leave;

  @override
  void initState() {
    super.initState();
    widget.skin
      ..holdWords(this)
      ..transcript.addListener(_onWords);
  }

  void _onWords() {
    if (widget.skin.transcript.value != null) return;
    _leave = Timer(_SlowField.leave, () => widget.skin.releaseWords(this));
  }

  @override
  void dispose() {
    _leave?.cancel();
    widget.skin
      ..releaseWords(this)
      ..transcript.removeListener(_onWords);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      const SizedBox(key: ValueKey('mine'), height: 40);
}
