/// The transcript of a voice row: the button's states by the host's
/// answers, the text it opens, where the row stays, what is selected and
/// copied, and the word being said.
///
/// **Seam:** `MessageMediaView` rows of a mounted `ChatScrollView` under a
/// `MediaTranscriptsScope` over `FakeTranscription`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show MediaStrings;
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show CustomSemanticsAction, RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/src/paint/media_word_tint.dart';

import '../support/media_scopes.dart';
import '../support/row_chat.dart';

const _id = MediaItemId('a');
const _android = MessageMediaPolicy.android();
const _ios = MessageMediaPolicy.ios();
const _desktop = MessageMediaPolicy.desktop();
final _web = MessageMediaPolicy.web(platform: TargetPlatform.macOS);
final Map<String, MessageMediaPolicy> _all = {
  'android': _android,
  'ios': _ios,
  'desktop': _desktop,
  'web': _web,
};
final TranscribedItem _item = RowChat.itemOf(_id);

const _text = 'one two three';
const _words = [
  TranscribedWord(start: 0, end: 3, from: Duration(seconds: 1)),
  TranscribedWord(start: 4, end: 7, from: Duration(seconds: 2)),
  TranscribedWord(start: 8, end: 13, from: Duration(seconds: 3)),
];

void main() {
  late RowChat chat;
  setUp(() => chat = RowChat());

  final button = find.byType(MediaTranscriptGlyph);
  final body = find.byType(ChatPlainTextBody);

  Future<void> pump(
    WidgetTester tester,
    MessageMediaPolicy policy, {
    ChatSelectionPolicy selection = const ChatSelectionPolicy.mobile(),
    int count = 1,
    MediaLayoutChrome chrome = MediaLayoutChrome.none,
    bool moves = false,
  }) async {
    if (chat.transcripts == null) chat.transcribes(policy);
    await chat.pump(
      tester,
      policy: policy,
      items: [MediaItemFixtures.voice(id: 'a')],
      selectionPolicy: selection,
      count: count,
      chrome: chrome,
      moves: moves,
    );
  }

  MediaTranscript shown(WidgetTester tester) =>
      tester.widget<MediaTranscriptGlyph>(button.first).transcript;

  String? textOf(WidgetTester tester) => body.evaluate().isEmpty
      ? null
      : tester.widget<ChatPlainTextBody>(body.first).text;

  Future<void> press(WidgetTester tester) async {
    chat.later();
    await chat.tap(tester, tester.getCenter(button.first));
  }

  group('the button', () {
    for (final MapEntry(key: name, value: policy) in _all.entries) {
      testWidgets('V-51, T-23 $name: a locked answer shows a lock and a tap '
          'is the host\'s; a hidden one shows no button', (tester) async {
        chat.transcription.setAccess(_item, TranscriptionAccess.locked);
        await pump(tester, policy);
        final asksOnTap = policy.rows.transcription.asksAccessOnTap;
        expect(shown(tester).isLocked, !asksOnTap);
        await press(tester);
        expect(chat.transcriptsRefused, [TranscriptionFailure.locked]);
        expect(chat.transcription.requests, isEmpty);
        expect(body, findsNothing);
        chat.transcription.setAccess(_item, TranscriptionAccess.hidden);
        await tester.pump();
        expect(button, asksOnTap ? findsOneWidget : findsNothing);
      });

      testWidgets('V-53, T-07 $name: works, opens, closes, opens again', (
        tester,
      ) async {
        await pump(tester, policy);
        await press(tester);
        expect(shown(tester).isLoading, isTrue);
        expect(chat.transcription.requests, [_item]);
        expect(body, findsNothing);
        chat.transcription.hear(_item, _text, isFinal: true);
        await tester.pump();
        final shortest = policy.rows.transcript.shortestLoad;
        expect(shown(tester).isLoading, shortest > Duration.zero);
        await tester.pump(shortest);
        await tester.pump();
        expect(shown(tester).isLoading, isFalse);
        expect(textOf(tester), _text);
        await press(tester);
        expect(body, findsNothing);
        await press(tester);
        expect(textOf(tester), _text);
        expect(chat.transcription.requests, hasLength(1));
        await tester.pumpAndSettle();
      });
    }

    testWidgets('the picture turns in its own time in a row that is built '
        'again on every frame', (tester) async {
      final look = _android.rows.transcript;
      Widget glyph({required bool open}) => Center(
        child: RepaintBoundary(
          child: SizedBox(
            width: 40,
            height: 40,
            child: MediaTranscriptGlyph(
              transcript: MediaTranscript(
                text: open ? const MediaTranscriptText.heard(_text) : null,
              ),
              look: look,
              color: const Color(0xFF000000),
            ),
          ),
        ),
      );
      Future<List<int>> pixels() async {
        final box = tester.renderObject<RenderRepaintBoundary>(
          find.ancestor(of: button, matching: find.byType(RepaintBoundary)),
        );
        return (await tester.runAsync(() async {
          final image = await box.toImage();
          final data = await image.toByteData();
          image.dispose();
          return data!.buffer.asUint8List().toList();
        }))!;
      }

      const frame = Duration(milliseconds: 16);
      Future<List<List<int>>> turn({required bool again}) async {
        await tester.pumpWidget(glyph(open: false));
        await tester.pumpWidget(glyph(open: true));
        final seen = <List<int>>[];
        for (var at = frame; at < look.motion.turn; at += frame) {
          if (again) {
            await tester.pumpWidget(glyph(open: true), duration: frame);
          } else {
            await tester.pump(frame);
          }
          seen.add(await pixels());
        }
        await tester.pump(frame);
        await tester.pump(frame);
        expect(tester.hasRunningAnimations, isFalse, reason: 'again: $again');
        await tester.pumpWidget(const SizedBox());
        return seen;
      }

      final alone = await turn(again: false);
      expect(await turn(again: true), alone);
    });

    for (final MapEntry(key: name, value: policy) in _all.entries) {
      testWidgets('$name: opened and closed, the row is at rest as soon as its '
          'longest motion is over', (tester) async {
        await pump(tester, policy, moves: true);
        await press(tester);
        chat.transcription.hear(_item, _text, isFinal: true);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        final MediaTranscriptMotion(:turn, :change, :text) =
            policy.rows.transcript.motion;
        final longest = [
          turn,
          change,
          text,
          policy.transition.move,
        ].reduce((a, b) => a > b ? a : b);
        const frame = Duration(milliseconds: 16);
        for (var time = 0; time < 2; time++) {
          await press(tester);
          for (var at = Duration.zero; at < longest + frame; at += frame) {
            await tester.pump(frame);
          }
          await tester.pump(frame);
          expect(tester.hasRunningAnimations, isFalse, reason: 'press $time');
        }
      });
    }

    testWidgets('a burst of taps asks once and leaves it open', (tester) async {
      await pump(tester, _android);
      for (var tap = 0; tap < 8; tap++) {
        await chat.tap(tester, tester.getCenter(button));
        chat.later(const Duration(milliseconds: 60));
      }
      expect(chat.transcription.requests, [_item]);
      expect(chat.state.isTranscriptOpen(_id), isTrue);
      chat.transcription.hear(_item, _text, isFinal: true);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    });

    testWidgets('T-16: a touch counts a little outside the box', (
      tester,
    ) async {
      await pump(tester, _android);
      final box = tester.getRect(button);
      expect(
        chat.partAt(box.topLeft - const Offset(7, 0)),
        MediaPart.transcriptButton,
      );
      expect(
        chat.partAt(box.topLeft - const Offset(9, 0)),
        isNot(MediaPart.transcriptButton),
      );
    });

    testWidgets('without the transcripts of a chat, the tap is the '
        "playback's", (tester) async {
      await chat.pump(
        tester,
        items: [MediaItemFixtures.voice(id: 'a')],
        transcripts: {_id: const MediaTranscript()},
      );
      await press(tester);
      expect(chat.intents, ['openTranscript']);
    });

    testWidgets('a screen reader is offered to open and to close it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, _ios);
      final strings = MediaScopes.strings;
      List<String?> offered() => [
        for (final id
            in tester
                    .getSemantics(find.byType(MediaWaveformView))
                    .getSemanticsData()
                    .customSemanticsActionIds ??
                const <int>[])
          CustomSemanticsAction.getAction(id)?.label,
      ];
      expect(offered(), contains(strings.transcribeAction));
      await press(tester);
      chat.transcription.hear(_item, _text, isFinal: true);
      await tester.pumpAndSettle();
      expect(offered(), contains(strings.closeTranscriptAction));
      semantics.dispose();
    });
  });

  group('the text', () {
    final closing = _android.copyWith(
      rows: _android.rows.copyWith(
        transcription: const TranscriptionPolicy(closeCancels: true),
      ),
    );

    for (final MapEntry(key: name, value: policy) in _all.entries) {
      testWidgets('T-26 $name: a tap on text still coming changes nothing', (
        tester,
      ) async {
        await pump(tester, policy);
        await press(tester);
        chat.transcription.hear(_item, 'one');
        await tester.pump(const Duration(seconds: 1));
        await press(tester);
        expect(textOf(tester), 'one');
        expect(chat.transcription.cancelled, isEmpty);
        expect(chat.transcription.requests, hasLength(1));
        chat.transcription.hear(_item, 'one', isFinal: true);
        await tester.pumpAndSettle();
      });
    }

    testWidgets('grows as it is heard; closing drops the request where a host '
        'wants that', (tester) async {
      await pump(tester, closing);
      await press(tester);
      chat.transcription.hear(_item, 'one');
      await tester.pump();
      expect(textOf(tester), 'one');
      expect(shown(tester).isLoading, isTrue);
      chat.transcription.hear(_item, 'one two');
      await tester.pump(const Duration(seconds: 1));
      expect(textOf(tester), 'one two');
      await press(tester);
      expect(body, findsNothing);
      expect(chat.transcription.cancelled, [_item]);
      await tester.pumpAndSettle();
    });

    test('a request outlives its chat, unless a host wants it dropped', () {
      for (final (policy, dropped) in [
        (_android, 0),
        (_ios, 0),
        (closing, 1),
      ]) {
        final transcription = FakeTranscription();
        final state = MessageMediaState();
        final item = MediaItemFixtures.voice(id: 'a');
        MediaTranscripts(
            chat: RowChat.chat,
            transcription: transcription,
            state: state,
            rows: policy.rows,
          )
          ..tap(item, message: 0)
          ..dispose();
        expect(transcription.cancelled, hasLength(dropped));
        state.dispose();
        transcription.dispose();
      }
    });

    final strings = ChromeStringsPresets.english.media;
    for (final (name, heard, failed) in [
      ('android', strings.transcriptEmpty, strings.transcriptFailed),
      ('ios', strings.transcriptEmpty, strings.transcriptFailed),
      ('desktop', strings.transcriptEmpty, strings.transcriptFailed),
      ('web', strings.transcriptFailed, strings.transcriptFailed),
    ]) {
      testWidgets('T-26 $name: nothing recognised, and a failure', (
        tester,
      ) async {
        await pump(tester, _all[name]!);
        await press(tester);
        chat.transcription.fail(_item, TranscriptionFailure.unreachable);
        await tester.pump();
        expect(shown(tester).isLoading, isFalse);
        expect(textOf(tester), failed);
        await press(tester);
        expect(chat.transcription.requests, hasLength(2));
        chat.transcription.hear(_item, '', isFinal: true);
        await tester.pump(const Duration(seconds: 1));
        expect(textOf(tester), heard);
        await tester.pumpAndSettle();
      });
    }

    const german = TranscribedLanguage('de');
    const nameless = TranscribedLanguage('xx');
    for (final (reason, language, words) in [
      (TranscriptionFailure.tooLong, null, strings.transcriptTooLong),
      (
        TranscriptionFailure.modelMissing,
        german,
        'Download German to transcribe this.',
      ),
      (
        TranscriptionFailure.modelMissing,
        null,
        'Download a language to transcribe this.',
      ),
      (
        TranscriptionFailure.downloadFailed,
        german,
        strings.transcriptDownloadFailed,
      ),
      (
        TranscriptionFailure.languageUnknown,
        null,
        strings.transcriptLanguageUnknown,
      ),
      (
        TranscriptionFailure.languageNotSupported,
        german,
        'German cannot be transcribed yet.',
      ),
      (
        TranscriptionFailure.languageNotSupported,
        nameless,
        'This language cannot be transcribed yet.',
      ),
      (TranscriptionFailure.other, null, strings.transcriptFailed),
    ]) {
      testWidgets('says why there is none: ${reason.name}, $language', (
        tester,
      ) async {
        for (final policy in _all.values) {
          chat = RowChat();
          await pump(tester, policy);
          await press(tester);
          chat.transcription.fail(_item, reason, language: language);
          await tester.pump();
          expect(textOf(tester), words);
          await tester.pumpAndSettle();
          await tester.pumpWidget(const SizedBox());
        }
      });
    }

    test('a reason without words of its own has those of any failure', () {
      final few = _stringsSaying('Failed');
      for (final reason in TranscriptionFailure.values) {
        expect(MediaTranscriptText.failed(reason).shownIn(few), 'Failed');
      }
    });

    for (final MapEntry(key: name, value: policy) in _all.entries) {
      testWidgets('$name: a model that arrives is told in its place, then the '
          'text comes', (tester) async {
        await pump(tester, policy);
        await press(tester);
        await tester.pump(policy.rows.transcript.shortestLoad);
        chat.transcription.download(
          _item,
          received: 1,
          total: 4,
          language: german,
        );
        await tester.pump();
        expect(
          textOf(tester),
          'Downloading German: ${strings.size(1)} / ${strings.size(4)}',
        );
        expect(shown(tester).isLoading, isTrue);
        expect(shown(tester).copied, isNull, reason: 'a notice');
        await press(tester);
        expect(chat.transcription.requests, hasLength(1));
        chat.transcription.hear(_item, _text, isFinal: true);
        await tester.pump();
        expect(textOf(tester), _text);
        await tester.pumpAndSettle();
      });
    }

    testWidgets('a look that does not tell of a model, or of a failure, only '
        'works', (tester) async {
      await pump(
        tester,
        _ios.copyWith(
          rows: _ios.rows.copyWith(
            transcript: MediaTranscriptLook.ios.copyWith(
              showsDownload: false,
              showsFailure: false,
            ),
          ),
        ),
      );
      await press(tester);
      chat.transcription.download(_item, received: 1, total: 4);
      await tester.pump();
      expect(body, findsNothing);
      expect(shown(tester).isLoading, isTrue);
      chat.transcription.fail(_item, TranscriptionFailure.other);
      await tester.pump();
      expect(body, findsNothing);
      expect(shown(tester).isLoading, isFalse);
      await tester.pumpAndSettle();
    });

    testWidgets('a model the user has to ask for: the host is told at every '
        'tap, and only of taps here', (tester) async {
      await pump(tester, _android);
      for (var tap = 1; tap <= 2; tap++) {
        await press(tester);
        chat.transcription.fail(
          _item,
          TranscriptionFailure.modelMissing,
          language: german,
        );
        await tester.pump();
        expect(chat.modelsMissing, List.filled(tap, german));
      }
      chat.transcription
        ..transcribe(_item)
        ..fail(_item, TranscriptionFailure.modelMissing, language: german);
      expect(chat.modelsMissing, hasLength(2));
      expect(chat.transcriptsRefused, isEmpty);
      await tester.pumpAndSettle();
    });

    test('a seam that refuses at once with the reason it had is heard too', () {
      final transcription = FakeTranscription()
        ..refusals[_item] = const TranscriptionState$Failed(
          TranscriptionFailure.modelMissing,
          language: german,
        );
      addTearDown(transcription.dispose);
      final state = MessageMediaState();
      addTearDown(state.dispose);
      final missing = <TranscribedLanguage?>[];
      final transcripts = MediaTranscripts(
        chat: RowChat.chat,
        transcription: transcription,
        state: state,
        rows: _ios.rows,
        onModelMissing: (_, language) => missing.add(language),
      );
      addTearDown(transcripts.dispose);
      final item = MediaItemFixtures.voice(id: 'a');
      transcripts
        ..tap(item, message: 0)
        ..tap(item, message: 0);
      expect(missing, [german, german]);
    });

    for (final MapEntry(key: name, value: policy) in _all.entries) {
      testWidgets('T-14 $name: the box laid out is the text painted', (
        tester,
      ) async {
        chat.transcription.restore(_item, List.filled(30, _text).join(' '));
        chat.state.setTranscriptOpen(_id, open: true);
        await pump(tester, policy);
        final engine = tester.renderObject<RenderBox>(
          find.byWidgetPredicate(
            (it) => '${it.runtimeType}' == 'MarkdownWidget',
          ),
        );
        final painted = tester.renderObject<RenderBox>(body).size;
        expect(painted.height, greaterThan(40));
        expect(
          engine.getDryLayout(BoxConstraints(maxWidth: painted.width)).height,
          painted.height,
        );
        final laid = tester.widget<MessageMediaView>(
          find.byType(MessageMediaView),
        );
        final row =
            (laid.layout.blocks.single as MediaBlock$FileStack).rows.single;
        expect(row.transcriptBox!.rect.size, painted);
        expect(
          laid.layout.size.height,
          row.transcriptBox!.rect.bottom +
              policy.rows.transcript.type.insets.bottom,
        );
        expect(row.voice!.transcriptButton, isNotNull);
      });
    }

    testWidgets('the time under it takes a line of its own only where the '
        'last line leaves it no room', (tester) async {
      double heightOf(String text) {
        final layout = _android.layout(
          MediaLayoutInput(
            items: [MediaItemFixtures.voice(id: 'a')],
            availableWidth: 300,
            text: MediaScopes.text,
            chrome: const MediaLayoutChrome(timeWidth: 60),
            transcripts: {
              _id: MediaTranscript(text: MediaTranscriptText.heard(text)),
            },
          ),
        );
        return layout.size.height;
      }

      final line = MediaScopes.text
          .measureOf(
            TextSpan(
              text: 'a',
              style: _android.rows.transcript.type.over(MediaScopes.text.style),
            ),
          )
          .height;
      expect(heightOf('a' * 14) - heightOf('a'), line);
      await tester.pump();
    });

    for (final (name, stays) in [('android', false), ('ios', true)]) {
      testWidgets('T-14 $name: a short text in the last row '
          '${stays ? 'keeps' : 'moves'} its top', (tester) async {
        chat.transcription.restore((
          chat: RowChat.chat,
          message: 11,
          item: _id,
        ), _text);
        await pump(tester, _all[name]!, count: 12);
        chat.controller.jumpTo(11);
        await tester.pumpAndSettle();
        final before = tester.getTopLeft(button.last).dy;
        chat.later();
        await chat.tap(tester, tester.getCenter(button.last));
        await tester.pumpAndSettle();
        expect(body, findsWidgets);
        final after = tester.getTopLeft(button.last).dy;
        expect(after, stays ? closeTo(before, .5) : lessThan(before));
      });
    }
  });

  group('selection and Copy', () {
    testWidgets('T-18 desktop: a drag selects in place, as the transcript of '
        'the message', (tester) async {
      chat.transcription.restore(_item, _text);
      chat.state.setTranscriptOpen(_id, open: true);
      await pump(
        tester,
        _desktop,
        selection: const ChatSelectionPolicy.desktop(),
      );
      final box = tester.getRect(body);
      expect(
        chat.partAt(box.topLeft + const Offset(4, 4)),
        MediaPart.transcriptText,
      );
      final gesture = await tester.startGesture(
        box.topLeft + const Offset(2, 6),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(chat.selection.textSelectionBody, ChatTextBody.transcript);
      expect(_text, contains(chat.selection.textSelectionPlainText()));
      expect(chat.intents, isEmpty);
    });

    for (final (name, inPlace) in [
      ('android', false),
      ('ios', false),
      ('desktop', true),
      ('web', true),
    ]) {
      testWidgets('T-18 $name: the text ${inPlace ? 'is' : 'is not'} a body '
          'that can be selected in the list', (tester) async {
        chat.transcription.restore(_item, _text);
        chat.state.setTranscriptOpen(_id, open: true);
        await pump(tester, _all[name]!);
        expect(
          chat.selection.hasBody(0, body: ChatTextBody.transcript),
          inPlace,
        );
        await press(tester);
        await tester.pumpAndSettle();
        expect(chat.selection.hasBody(0), isFalse);
      });
    }

    test("T-18: the message's Copy takes the caption, then the open "
        'transcript where the platform says so', () {
      const open = MediaTranscript(text: MediaTranscriptText.heard(_text));
      const notice = MediaTranscript(text: MediaTranscriptText.nothing());
      for (final MapEntry(key: name, value: policy) in _all.entries) {
        final look = policy.rows.transcript;
        final takes = name != 'web';
        expect(
          look.copyOf(caption: 'cap', transcript: open),
          takes ? 'cap\n\n$_text' : 'cap',
          reason: name,
        );
        expect(look.copyOf(transcript: open), takes ? _text : null);
        expect(look.copyOf(transcript: const MediaTranscript()), isNull);
        expect(look.copyOf(transcript: notice), isNull);
      }
    });
  });

  group('the word being said', () {
    Future<void> open(WidgetTester tester, MessageMediaPolicy policy) async {
      chat.transcription.restore(_item, _text, words: _words);
      chat.state.setTranscriptOpen(_id, open: true);
      await pump(tester, policy);
      chat.playback.toggle(_id);
      await tester.pump();
    }

    testWidgets('V-57, T-27: is tinted on android, and no word elsewhere', (
      tester,
    ) async {
      await open(tester, _android);
      final text = tester.widget<ChatPlainTextBody>(body);
      expect(text.underlay, isNotNull);
      final canvas = find.descendant(
        of: body,
        matching: find.byType(CustomPaint),
      );
      expect(canvas, isNot(paints..path()));
      chat.playback.tick(const Duration(milliseconds: 2500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 230));
      expect(canvas, paints..path());
      chat.playback.toggle(_id);
      await tester.pumpAndSettle();

      chat = RowChat();
      await open(tester, _ios);
      expect(tester.widget<ChatPlainTextBody>(body).underlay, isNull);
      chat.playback.toggle(_id);
      await tester.pumpAndSettle();
    });

    testWidgets('is tinted in a text still coming, and keeps its tint as the '
        'text grows', (tester) async {
      await pump(tester, _android);
      await press(tester);
      chat.transcription.hear(_item, 'one two', words: _words.sublist(0, 2));
      await tester.pump(const Duration(seconds: 1));
      chat.playback
        ..toggle(_id)
        ..tick(const Duration(milliseconds: 1500));
      await tester.pump();
      await tester.pump();
      MediaWordTint tint() =>
          tester.widget<ChatPlainTextBody>(body).underlay! as MediaWordTint;
      expect(tint().word, _words.first);
      final same = tint();
      chat.transcription.hear(_item, _text, words: _words);
      await tester.pump();
      await tester.pump();
      expect(tint(), same);
      expect(tint().word, _words.first);
      chat.transcription.hear(_item, _text, isFinal: true, words: _words);
      chat.playback.toggle(_id);
      await tester.pumpAndSettle();
    });

    test('is the last one begun', () {
      int? at(int ms) =>
          TranscribedWord.indexAt(_words, Duration(milliseconds: ms));
      expect(
        [at(0), at(999), at(1000), at(1999), at(2000), at(9000)],
        [null, null, 0, 0, 1, 2],
      );
    });
  });

  testWidgets('another design: its own look, run and button', (tester) async {
    final own = _android.copyWith(
      rows: _android.rows.copyWith(
        transcript: MediaTranscriptLook.android.copyWith(
          type: const MediaTranscriptType(size: 20, insets: EdgeInsets.all(30)),
          motion: const MediaTranscriptMotion(run: MediaOutlineRun.steady()),
          selection: MediaTranscriptSelection.inPlace,
        ),
        voice: _android.rows.voice.copyWith(
          slots: MediaVoiceRowSlots(
            transcriptButton: (_, data, _) => ColoredBox(
              key: const ValueKey('own'),
              color: Colors.red,
              child: Text('${data.fileRow!.transcript!.isOpen}'),
            ),
          ),
        ),
      ),
    );
    chat.transcription.restore(_item, _text);
    await pump(tester, own);
    expect(find.text('false'), findsOneWidget);
    chat.later();
    await chat.tap(tester, tester.getCenter(find.byKey(const ValueKey('own'))));
    await tester.pumpAndSettle();
    expect(find.text('true'), findsOneWidget);
    final text = tester.widget<ChatPlainTextBody>(body);
    expect(text.style.fontSize, 20);
    expect(
      tester.getTopLeft(body).dx -
          tester.getTopLeft(find.byType(MessageMediaView)).dx,
      30,
    );
    expect(chat.selection.hasBody(0), isTrue);
    expectChromeText(tester);
  });
}

/// Strings of a host that has one line for every failure.
MediaStrings _stringsSaying(String failed) {
  String word(Object? _) => '';
  return MediaStrings(
    photoKind: '',
    videoKind: '',
    animationKind: '',
    fileKind: '',
    duration: word,
    size: word,
    downloadProgress: word,
    downloadAction: '',
    cancelDownloadAction: '',
    optionsAction: '',
    pagePreview: '',
    fileProgress: (_, _) => '',
    fileInfo: (_, _) => '',
    fileDownload: '',
    fileOpenWith: '',
    fileCancel: '',
    transcriptFailed: failed,
  );
}
