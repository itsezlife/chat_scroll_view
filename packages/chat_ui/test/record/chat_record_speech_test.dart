/// What can be done with the words of a recording while they are written, and
/// that the recording does not depend on them.
///
/// **Seam:** `ChatRecordController` over a session that writes down.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'chat_record_rig.dart';

const _english = SpokenLanguage('en');
const _german = SpokenLanguage('de');
const _words = SpokenText([
  SpokenWord('one', start: Duration.zero, end: Duration(milliseconds: 500)),
  SpokenWord(
    ' two',
    start: Duration(milliseconds: 500),
    end: Duration(seconds: 1),
  ),
]);

void main() {
  late FakeRecordTextSink sink;
  late int settings;

  void run(
    String what,
    void Function(ChatRecordRig rig) body, {
    RecordSpeechAccess access = RecordSpeechAccess.besideVoice,
    ChatRecordPolicy policy = ChatRecordPolicy.android,
  }) => test(what, () {
    fakeAsync((async) {
      sink = FakeRecordTextSink();
      settings = 0;
      body(
        ChatRecordRig(
          async,
          policy: policy,
          onSpeechSettings: () => settings++,
          speech: RecordSpeech(
            recogniser: FakeRecordRecogniser(),
            sink: sink,
            accessFor: (_) => access,
            languagesFor: (_) => const [_english, _german],
          ),
        ),
      );
      async.flushMicrotasks();
    });
  });

  LiveSpeech? speechOf(ChatRecordRig rig) => switch (rig.phase) {
    RecordPhase$RecordingLocked(:final recording) => recording.speech,
    RecordPhase$DictatingLocked(:final dictation) => dictation.speech,
    RecordPhase$Finishing(:final speech) => speech,
    RecordPhase$Preview(:final speech) => speech,
    _ => null,
  };

  group('the recording does not depend on its words', () {
    for (final (moment, text) in [
      ('before a word', const SpokenText()),
      ('after some', _words),
    ]) {
      run('a recogniser that fails $moment leaves it whole', (rig) {
        rig
          ..lock()
          ..session.hear(text)
          ..session.tellSpeech(
            (speech) => speech.copyWith(
              stage: const LiveSpeechStage.failed(SpeechFailure.unavailable()),
            ),
          );
        expect(rig.record.value.isRecording, isTrue);
        expect(rig.refusals, isEmpty);
        rig.session.record(const Duration(seconds: 2));
        rig.record.tap(RecordButton.pause);
        rig.async.flushMicrotasks();
        expect(rig.take!.duration, const Duration(seconds: 3));
        rig.record.activate();
        rig.async.flushMicrotasks();
        expect(rig.takes, hasLength(1));
        expect(rig.takes.single.$2.duration, const Duration(seconds: 3));
        expect(sink.sent, isEmpty);
      });
    }
  });

  test('the button dictates once there is who writes down, and no longer once '
      'there is not', () {
    fakeAsync((async) {
      final access = ValueNotifier(RecordSpeechAccess.none);
      final rig = ChatRecordRig(
        async,
        speech: RecordSpeech(
          recogniser: FakeRecordRecogniser(),
          sink: FakeRecordTextSink(),
          accessFor: (_) => access.value,
          changes: access,
        ),
      );
      expect(rig.record.value.dictation, RecordDictationOffer.none);
      access.value = RecordSpeechAccess.insteadOfVoice;
      expect(rig.record.value.dictation, RecordDictationOffer.hold);
      access.value = RecordSpeechAccess.none;
      expect(rig.record.value.dictation, RecordDictationOffer.none);
      rig.record.dispose();
      access.value = RecordSpeechAccess.insteadOfVoice;
    });
  });

  group('the words go at once', () {
    run('a burst of taps stops the recording and sends them once', (rig) {
      rig
        ..lock()
        ..session.hear(_words);
      for (var i = 0; i < 5; i++) {
        rig.record.sendText();
      }
      rig.async.flushMicrotasks();
      expect(sink.sent, [('chat', 'one two')]);
      expect(rig.takes, isEmpty);
      expect(rig.phase, isA<RecordPhase$Idle>());
    });

    run('not before there are any', (rig) {
      rig
        ..lock()
        ..record.sendText();
      rig.async.flushMicrotasks();
      expect(rig.record.value.isRecording, isTrue);
    });

    run('a text that was not taken leaves the voice in its preview', (rig) {
      sink.takesEverything = false;
      rig
        ..lock()
        ..session.hear(_words)
        ..record.sendText();
      rig.async.flushMicrotasks();
      expect(rig.take, isNotNull);
      expect(rig.takes, isEmpty);
    });

    run('a take recorded after one is not sent by itself', (rig) {
      rig
        ..lock()
        ..session.hear(_words)
        ..record.sendText();
      rig.async.flushMicrotasks();
      rig.wait(1000);
      rig
        ..lock()
        ..session.hear(_words)
        ..record.tap(RecordButton.pause);
      rig.async.flushMicrotasks();
      expect(rig.take, isNotNull);
      expect(sink.sent, hasLength(1));
    });

    run(
      'not where the platform waits for the pause',
      (rig) {
        rig
          ..lock()
          ..session.hear(_words)
          ..record.sendText();
        rig.async.flushMicrotasks();
        expect(rig.record.value.isRecording, isTrue);
      },
      policy: ChatRecordPolicy.android.copyWith(
        liveText: RecordLiveTextPolicy.android.copyWith(
          sendsWhileListening: false,
        ),
      ),
    );
  });

  group('the language', () {
    run('a picked one is written anew, a second tap on it does nothing', (rig) {
      rig
        ..lock()
        ..session.hear(_words)
        ..record.pickLanguage(_german);
      expect(speechOf(rig)!.language, _german);
      expect(speechOf(rig)!.text.isEmpty, isTrue);
      rig.session.hear(_words);
      rig.record.pickLanguage(_german);
      expect(speechOf(rig)!.text.isEmpty, isFalse);
      rig.record.pickLanguage(null);
      expect(speechOf(rig)!.isLanguagePicked, isFalse);
    });

    run('the one whose model waits is asked for though it is picked', (rig) {
      rig
        ..lock()
        ..record.pickLanguage(_german)
        ..session.hear(_words)
        ..session.tellSpeech(
          (speech) =>
              speech.copyWith(stage: const LiveSpeechStage.needsModel(_german)),
        )
        ..record.pickLanguage(_german);
      expect(
        speechOf(rig)!.text.isEmpty,
        isTrue,
        reason: 'the session was asked',
      );
    });

    run('none is picked once the recogniser is over', (rig) {
      rig
        ..lock()
        ..session.hear(_words)
        ..session.tellSpeech(
          (speech) => speech.copyWith(stage: const LiveSpeechStage.done()),
        )
        ..record.pickLanguage(_german);
      expect(speechOf(rig)!.language, isNull);
    });
  });

  group('the last words', () {
    void waits(ChatRecordRig rig) {
      rig.session.holdsWords = true;
      rig
        ..lock()
        ..session.hear(_words)
        ..record.activate();
      rig.async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$Finishing>());
    }

    run(
      'are waited for, and skipped once however often it is tapped',
      (rig) {
        waits(rig);
        for (var i = 0; i < 4; i++) {
          rig.record.skipLastWords();
        }
        rig.async.flushMicrotasks();
        expect(sink.sent, [('chat', 'one two')]);
      },
      access: RecordSpeechAccess.insteadOfVoice,
    );

    run('a dictation taken back is gone', (rig) {
      waits(rig);
      rig.record.takeTextBack();
      rig.async.flushMicrotasks();
      expect(sink.sent, isEmpty);
      expect(rig.phase, isA<RecordPhase$Idle>());
    }, access: RecordSpeechAccess.insteadOfVoice);

    run('a take taken back is in its preview, and a second tap does not '
        'throw it away', (rig) {
      rig.session.holdsWords = true;
      rig
        ..lock()
        ..session.hear(_words)
        ..record.tap(RecordButton.pause);
      rig.async.flushMicrotasks();
      rig.record.sendText();
      rig.async.flushMicrotasks();
      expect(rig.phase, isA<RecordPhase$Finishing>());
      rig.record
        ..takeTextBack()
        ..takeTextBack();
      rig.async.flushMicrotasks();
      expect(rig.take, isNotNull);
      expect(sink.sent, isEmpty);
    });
  });

  group('the settings', () {
    run('pause what is recorded first, and open once in a burst', (rig) {
      rig.lock();
      for (var i = 0; i < 4; i++) {
        rig.record.openSpeechSettings();
        rig.wait(20);
      }
      expect(rig.take, isNotNull);
      expect(settings, 0);
      rig.wait(300);
      expect(settings, 1);
    });

    run('open at once from a take, once in a burst', (rig) {
      rig.preview();
      for (var i = 0; i < 4; i++) {
        rig.record.openSpeechSettings();
        rig.wait(20);
      }
      expect(settings, 1);
      expect(rig.take, isNotNull);
    });

    run('do not open once the chat is gone', (rig) {
      rig
        ..lock()
        ..record.openSpeechSettings()
        ..record.dispose();
      rig.wait(1000);
      expect(settings, 0);
    });
  });
}
