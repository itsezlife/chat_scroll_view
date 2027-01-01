/// The ready transcription: routes, kept texts and access over recognisers of
/// finished recordings.
///
/// **Seam:** [Transcription], as [ClipTranscription] fills it, over the
/// recognisers' fakes and a store in memory.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;

const _chat = CachedChatId('chat');
const _secret = CachedChatId('secret');
const _english = TranscribedLanguage('en');
const _german = TranscribedLanguage('de');

TranscribedItem _item(
  String id, {
  int message = 1,
  CachedChatId chat = _chat,
}) => (chat: chat, message: message, item: MediaItemId(id));

final TranscribedItem _a = _item('a');
final TranscribedItem _b = _item('b');
const _keyA = ContentKey.document('a');

ClipHearing _heard(
  String text, {
  String? language,
  SpeechPlace place = SpeechPlace.device,
}) => ClipHearing.heard(
  HeardClip(
    text: _timed(text),
    language: language == null ? null : SpokenLanguage(language),
    writer: SpeechWriter(place: place, name: 'model-1'),
  ),
);

// One piece per word, a second each.
SpokenText _timed(String text) => text.isEmpty
    ? const SpokenText()
    : SpokenText([
        for (final (index, word) in text.split(' ').indexed)
          SpokenWord(
            index == 0 ? word : ' $word',
            start: Duration(seconds: index),
            end: Duration(seconds: index + 1),
          ),
      ]);

final class _Rig {
  _Rig({
    bool hasDevice = true,
    bool hasServer = false,
    TranscriptionRoutePolicy policy = TranscriptionRoutePolicy.device,
    FakeTranscriptStore? store,
  }) : device = hasDevice ? FakeClipRecogniser(holds: true) : null,
       server = hasServer
           ? FakeClipRecogniser(
               holds: true,
               writer: const SpeechWriter(
                 place: SpeechPlace.server,
                 name: 'service',
               ),
             )
           : null,
       store = store ?? FakeTranscriptStore() {
    transcription = ClipTranscription(
      device: device,
      server: server,
      policy: policy,
      store: this.store,
      recordingOf: (item) => recordings[item.item] ?? _recordingOf(item),
      accessOf: (item, place) =>
          access[item] ?? accessAt[place] ?? TranscriptionAccess.allowed,
      accessChanges: accessChanges,
    );
    addTearDown(transcription.dispose);
  }

  final FakeClipRecogniser? device;
  final FakeClipRecogniser? server;
  final FakeTranscriptStore store;
  final Map<TranscribedItem, TranscriptionAccess> access = {};
  final Map<SpeechPlace, TranscriptionAccess> accessAt = {};
  final ChangeNotifier accessChanges = _Changes();

  /// Answers in place of the usual recording of an item.
  final Map<MediaItemId, TranscribedRecording> recordings = {};
  final Set<MediaItemId> gone = {};
  late final ClipTranscription transcription;

  TranscribedRecording? _recordingOf(TranscribedItem item) {
    if (gone.contains(item.item)) return null;
    return recording(
      (item.item as MediaItemId$Host).value,
      isSecret: item.chat == _secret,
    );
  }

  static TranscribedRecording recording(
    String id, {
    bool isSecret = false,
    bool mayBeKept = true,
  }) => TranscribedRecording(
    key: ContentKey.document(id),
    mimeType: 'audio/ogg',
    open: () async => ClipFile.bytes(Uint8List(1)),
    isSecret: isSecret,
    mayBeKept: mayBeKept,
  );

  TranscriptionState stateOf(TranscribedItem item) =>
      transcription.stateOf(item).value;

  void tellAccess() => (accessChanges as _Changes).tell();
}

final class _Changes extends ChangeNotifier {
  void tell() => notifyListeners();
}

extension on FakeClipListening {
  /// Tells [hearing] and waits until it has arrived.
  Future<void> say(ClipHearing hearing) async {
    await tell(hearing);
    await pumpEventQueue();
  }
}

void main() {
  TranscriptionContract.run(() {
    final rig = _Rig();
    final device = rig.device!;
    SpokenLanguage? spoken(TranscribedLanguage? language) =>
        language == null ? null : SpokenLanguage(language.tag);
    return TranscriptionHarness(
      transcription: rig.transcription,
      item: _a,
      other: _b,
      setAccess: (item, access) {
        rig.access[item] = access;
        rig.tellAccess();
      },
      hear: (_, text, {required isFinal, words = const [], language}) {
        final written = text.isEmpty
            ? const SpokenText()
            : SpokenText.untimed(text);
        return device.last.say(
          !isFinal
              ? ClipHearing.hearing(written)
              : written.isEmpty
              ? const ClipHearing.failed(SpeechFailure.noSpeech())
              : ClipHearing.heard(
                  HeardClip(
                    text: written,
                    language: spoken(language),
                    writer: device.writer,
                  ),
                ),
        );
      },
      fail: (_, reason, {language}) => device.last.say(
        ClipHearing.failed(switch (reason) {
          TranscriptionFailure.unreachable => const SpeechFailure.unreachable(),
          TranscriptionFailure.tooLong => const SpeechFailure.tooLong(),
          TranscriptionFailure.languageNotSupported =>
            SpeechFailure.languageNotSupported(spoken(language)),
          _ => const SpeechFailure.failed(),
        }),
      ),
      download: (_, {required received, required total, language}) =>
          device.last.say(
            ClipHearing.downloading(
              SpeechDownload(received: received, total: total),
              language: spoken(language),
            ),
          ),
      requests: () => [
        for (final FakeClipListening(:language) in device.listenings)
          language == null ? null : TranscribedLanguage(language.tag),
      ],
    );
  });

  TranscriptStoreContract.run(() => FakeTranscriptStore(isAsync: true));

  group('the recogniser', () {
    test('gets the recording as the host describes it', () {
      final rig = _Rig();
      rig.recordings[const MediaItemId('a')] = TranscribedRecording(
        key: _keyA,
        mimeType: 'video/mp4',
        open: () async => ClipFile.bytes(Uint8List(1)),
        isSecret: false,
        duration: const Duration(seconds: 9),
        context: const SpeechContext(title: 'Anna'),
      );
      rig.transcription.transcribe(_a);

      final clip = rig.device!.last.clip;
      expect(clip.key, _keyA);
      expect(clip.mimeType, 'video/mp4');
      expect(clip.duration, const Duration(seconds: 9));
      expect(clip.context, const SpeechContext(title: 'Anna'));
    });

    test('has its words placed in the text, with their times', () async {
      final rig = _Rig()..transcription.transcribe(_a);
      const words = [
        TranscribedWord(
          start: 0,
          end: 4,
          from: Duration.zero,
          to: Duration(seconds: 1),
        ),
        TranscribedWord(
          start: 5,
          end: 8,
          from: Duration(seconds: 1),
          to: Duration(seconds: 2),
        ),
      ];
      await rig.device!.last.say(ClipHearing.hearing(_timed('good day')));
      expect(
        rig.stateOf(_a),
        const TranscriptionState.partial('good day', words: words),
      );
      await rig.device!.last.say(_heard('good day', language: 'en'));
      expect(
        rig.stateOf(_a),
        const TranscriptionState.done(
          'good day',
          words: words,
          language: _english,
        ),
      );
    });

    test('that gives way waits, and what was heard stays meanwhile', () async {
      final rig = _Rig()..transcription.transcribe(_a);
      await rig.device!.last.say(ClipHearing.hearing(_timed('good')));
      await rig.device!.last.say(const ClipHearing.waiting());
      await rig.device!.last.say(const ClipHearing.hearing());
      expect(rig.stateOf(_a), isA<TranscriptionState$Partial>());
    });

    for (final (reason, failure, language) in [
      (
        const SpeechFailure.noModel(language: SpokenLanguage('de')),
        TranscriptionFailure.modelMissing,
        _german,
      ),
      (
        const SpeechFailure.noModel(
          language: SpokenLanguage('de'),
          fetchFailed: true,
        ),
        TranscriptionFailure.downloadFailed,
        _german,
      ),
      (
        const SpeechFailure.languageUnknown(),
        TranscriptionFailure.languageUnknown,
        null,
      ),
      (
        const SpeechFailure.languageNotSupported(SpokenLanguage('de')),
        TranscriptionFailure.languageNotSupported,
        _german,
      ),
      (const SpeechFailure.tooLong(), TranscriptionFailure.tooLong, null),
      (
        const SpeechFailure.soundNotSupported(),
        TranscriptionFailure.mediaMissing,
        null,
      ),
      (
        const SpeechFailure.unreachable(),
        TranscriptionFailure.unreachable,
        null,
      ),
      (const SpeechFailure.tooMany(), TranscriptionFailure.tooMany, null),
      (const SpeechFailure.unavailable(), TranscriptionFailure.other, null),
      (const SpeechFailure.failed(), TranscriptionFailure.other, null),
    ]) {
      test('fails with $reason: ${failure.name}, and no server is asked though '
          'it may be', () async {
        final rig = _Rig(
          hasServer: true,
          policy: TranscriptionRoutePolicy.deviceThenServer,
        )..transcription.transcribe(_a);
        await rig.device!.last.say(ClipHearing.failed(reason));

        expect(
          rig.stateOf(_a),
          TranscriptionState.failed(failure, language: language),
        );
        expect(rig.server!.listenings, isEmpty);
        expect(rig.store.kept, isEmpty);
      });
    }

    test('is told of in the diagnostics, without ids or words', () async {
      final diagnostics = RecordingDiagnostics.install();
      final rig = _Rig()..transcription.transcribe(_a);
      await rig.device!.last.say(
        const ClipHearing.failed(SpeechFailure.tooMany()),
      );
      final event = diagnostics.events.single;
      expect(event.op, ClipTranscriptionOp.notHeard);
      expect(event.fields, {'place': 'device', 'reason': 'tooMany'});
    });
  });

  group('the route', () {
    test('by default the device alone: a server is not asked for what the '
        'device refuses', () {
      final rig = _Rig(hasServer: true);
      rig.device!.refusal = const SpeechFailure.noModel();
      rig.transcription.transcribe(_a);

      expect(
        rig.stateOf(_a),
        const TranscriptionState.failed(TranscriptionFailure.modelMissing),
      );
      expect(rig.server!.listenings, isEmpty);
    });

    test(
      'a server takes what the device refuses, where the host allows it',
      () {
        final rig = _Rig(
          hasServer: true,
          policy: TranscriptionRoutePolicy.deviceThenServer,
        )..transcription.transcribe(_a);
        expect(rig.server!.listenings, isEmpty);

        rig.device!.refusal = const SpeechFailure.tooLong();
        rig.transcription.transcribe(_b);
        expect(rig.device!.listenings, hasLength(1));
        expect(rig.server!.listenings, hasLength(1));
      },
    );

    test('another policy is a server by default', () {
      final rig = _Rig(hasServer: true)..transcription.transcribe(_a);
      rig.transcription.policy = TranscriptionRoutePolicy.serverThenDevice;
      rig.transcription.transcribe(_b);

      expect(rig.device!.listenings.single.clip.key, _keyA);
      expect(rig.device!.last.isLetGo, isFalse, reason: 'it is heard out');
      expect(
        rig.server!.listenings.single.clip.key,
        const ContentKey.document('b'),
      );
    });

    test('a secret recording never goes to a server, by any policy', () {
      for (final policy in [
        TranscriptionRoutePolicy.device,
        TranscriptionRoutePolicy.deviceThenServer,
        TranscriptionRoutePolicy.serverThenDevice,
      ]) {
        final rig = _Rig(hasServer: true, policy: policy);
        final item = _item('a', chat: _secret);
        rig.transcription.transcribe(item);
        expect(rig.device!.listenings, hasLength(1));

        rig.device!.refusal = const SpeechFailure.tooLong();
        final other = _item('b', chat: _secret);
        expect(
          rig.transcription.accessTo(other).value,
          TranscriptionAccess.tooLong,
        );
        rig.transcription.transcribe(other);
        expect(rig.server!.listenings, isEmpty);
      }
      final alone = _Rig(
        hasDevice: false,
        hasServer: true,
        policy: TranscriptionRoutePolicy.serverThenDevice,
      );
      final item = _item('a', chat: _secret);
      expect(
        alone.transcription.accessTo(item).value,
        TranscriptionAccess.hidden,
      );
      alone.transcription.transcribe(item);
      expect(alone.server!.listenings, isEmpty);
    });

    test('a secret recording does not join the same one on a server', () {
      final rig = _Rig(
        hasServer: true,
        policy: TranscriptionRoutePolicy.serverThenDevice,
      );
      rig.transcription
        ..transcribe(_a)
        ..transcribe(_item('a', chat: _secret));

      expect(rig.server!.listenings, hasLength(1));
      expect(rig.device!.listenings, hasLength(1));
    });

    test('a server loses its leave: what it hears is taken back and heard on '
        'the device', () async {
      final rig = _Rig(
        hasServer: true,
        policy: TranscriptionRoutePolicy.serverThenDevice,
      )..transcription.transcribe(_a);
      rig.transcription.policy = TranscriptionRoutePolicy.device;

      expect(rig.server!.last.isLetGo, isTrue);
      expect(rig.stateOf(_a), TranscriptionState.pending);
      await rig.server!.last.say(_heard('late'));
      await rig.device!.last.say(_heard('here'));
      expect(rig.stateOf(_a), isA<TranscriptionState$Done>());
      expect(rig.store.kept[_keyA]!.text, 'here');
    });

    test(
      'is read after the store: a leave taken back meanwhile holds',
      () async {
        final rig = _Rig(
          hasServer: true,
          policy: TranscriptionRoutePolicy.serverThenDevice,
          store: FakeTranscriptStore(isAsync: true),
        )..transcription.transcribe(_a);
        rig.transcription.policy = TranscriptionRoutePolicy.device;
        await pumpEventQueue();

        expect(rig.server!.listenings, isEmpty);
        expect(rig.device!.listenings, hasLength(1));
      },
    );
  });

  group('access', () {
    test('no recogniser: nobody sees a button', () {
      final rig = _Rig(hasDevice: false);
      expect(rig.transcription.accessTo(_a).value, TranscriptionAccess.hidden);
      rig.transcription.transcribe(_a);
      expect(
        rig.stateOf(_a),
        const TranscriptionState.failed(TranscriptionFailure.hidden),
      );
    });

    for (final (refusal, access) in [
      (const SpeechFailure.unavailable(), TranscriptionAccess.hidden),
      (const SpeechFailure.soundNotSupported(), TranscriptionAccess.hidden),
      (const SpeechFailure.tooLong(), TranscriptionAccess.tooLong),
      (const SpeechFailure.noModel(), TranscriptionAccess.allowed),
      (const SpeechFailure.languageNotSupported(), TranscriptionAccess.allowed),
    ]) {
      test('follows the recogniser: $refusal is ${access.name}', () {
        final rig = _Rig();
        final watched = rig.transcription.accessTo(_a);
        expect(watched.value, TranscriptionAccess.allowed);
        rig.device!.refusal = refusal;
        expect(watched.value, access);
        rig.device!.refusal = null;
        expect(watched.value, TranscriptionAccess.allowed);
      });
    }

    test('the host has a rule per place', () {
      final rig = _Rig(hasServer: true);
      rig.accessAt[SpeechPlace.server] = TranscriptionAccess.locked;
      final watched = rig.transcription.accessTo(_a);
      expect(watched.value, TranscriptionAccess.allowed);

      rig.transcription.policy = TranscriptionRoutePolicy.serverThenDevice;
      expect(watched.value, TranscriptionAccess.locked);
      rig.transcription.transcribe(_a);
      expect(
        rig.stateOf(_a),
        const TranscriptionState.failed(TranscriptionFailure.locked),
      );
      expect(rig.server!.listenings, isEmpty);
    });

    test('an item that is not found keeps the answer it had', () {
      final rig = _Rig();
      rig.access[_a] = TranscriptionAccess.locked;
      final watched = rig.transcription.accessTo(_a);
      rig.gone.add(_a.item);
      rig.tellAccess();
      expect(watched.value, TranscriptionAccess.locked);
      rig.transcription.transcribe(_a);
      expect(
        rig.stateOf(_a),
        const TranscriptionState.failed(TranscriptionFailure.mediaMissing),
      );
    });
  });

  group('one recording in several messages', () {
    test('is heard once; who joins has what was heard', () async {
      final rig = _Rig();
      final copy = _item('a', message: 2);
      rig.transcription.transcribe(_a);
      await rig.device!.last.say(ClipHearing.hearing(_timed('good')));
      rig.transcription.transcribe(copy);
      expect(rig.stateOf(copy), rig.stateOf(_a));

      await rig.device!.last.say(_heard('good day'));
      expect(rig.stateOf(copy), isA<TranscriptionState$Done>());
      expect(rig.stateOf(copy), rig.stateOf(_a));
      expect(rig.device!.listenings, hasLength(1));
    });

    test('goes on until the last of them is cancelled', () {
      final rig = _Rig();
      final copy = _item('a', message: 2);
      rig.transcription
        ..transcribe(_a)
        ..transcribe(copy)
        ..cancel(_a);
      expect(rig.device!.last.isLetGo, isFalse);
      rig.transcription.cancel(copy);
      expect(rig.device!.last.isLetGo, isTrue);

      rig.transcription.transcribe(_a);
      expect(rig.device!.listenings, hasLength(2));
    });

    test('in another language is another hearing', () {
      final rig = _Rig();
      rig.transcription
        ..transcribe(_a)
        ..transcribe(_item('a', message: 2), language: _german);
      expect(rig.device!.listenings.map((heard) => heard.language), [
        null,
        const SpokenLanguage('de'),
      ]);
    });
  });

  group('what is kept', () {
    test('has the language, the place and the writer', () async {
      final rig = _Rig(
        hasServer: true,
        policy: TranscriptionRoutePolicy.serverThenDevice,
      )..transcription.transcribe(_a);
      await rig.server!.last.say(
        _heard('one', language: 'en', place: SpeechPlace.server),
      );
      expect(
        rig.store.kept[_keyA],
        const KeptTranscript(
          'one',
          words: [
            TranscribedWord(
              start: 0,
              end: 3,
              from: Duration.zero,
              to: Duration(seconds: 1),
            ),
          ],
          language: _english,
          place: SpeechPlace.server,
          writer: 'model-1',
        ),
      );
    });

    for (final isAsync in [false, true]) {
      test('is there after a restart, whoever wrote it; a store that answers '
          '${isAsync ? 'later' : 'at once'}', () async {
        final store = FakeTranscriptStore(isAsync: isAsync);
        // As an earlier build kept it.
        store.kept[_keyA] = const KeptTranscript('before');
        final rig = _Rig(store: store);
        final state = rig.transcription.stateOf(_a);
        if (isAsync) {
          expect(state.value, TranscriptionState.none);
          rig.transcription.transcribe(_a);
          expect(state.value, TranscriptionState.pending);
          await pumpEventQueue();
        }
        expect(state.value, const TranscriptionState.done('before'));
        rig.transcription.transcribe(_a);
        expect(rig.device!.listenings, isEmpty);
      });
    }

    test('gives way to one asked for in a language, and is used for one in '
        'its own', () async {
      final store = FakeTranscriptStore();
      store.kept[_keyA] = const KeptTranscript('once', language: _english);
      final rig = _Rig(store: store);
      rig.transcription.transcribe(
        _item('a', message: 2),
        language: const TranscribedLanguage('EN'),
      );
      expect(rig.device!.listenings, isEmpty);

      rig.transcription
        ..stateOf(_a)
        ..transcribe(_a, language: _german);
      await rig.device!.last.say(_heard('eins', language: 'de'));
      expect(store.kept[_keyA]!.text, 'eins');
      expect(store.kept[_keyA]!.language, _german);
    });

    test('nothing said is kept too, but not over a text when it was asked for '
        'in a language', () async {
      final rig = _Rig()..transcription.transcribe(_a);
      await rig.device!.last.say(
        const ClipHearing.failed(SpeechFailure.noSpeech()),
      );
      expect(rig.stateOf(_a), const TranscriptionState.done(''));
      expect(
        rig.store.kept[_keyA],
        const KeptTranscript('', place: SpeechPlace.device),
      );

      rig.store.kept[_keyA] = const KeptTranscript('once', language: _english);
      final copy = _item('a', message: 2);
      rig.transcription
        ..stateOf(copy)
        ..transcribe(copy, language: _german);
      await rig.device!.last.say(
        const ClipHearing.failed(SpeechFailure.noSpeech()),
      );
      expect(rig.store.kept[_keyA]!.text, 'once');
    });

    test('is not what may not outlive its message', () async {
      final rig = _Rig();
      rig.store.kept[_keyA] = const KeptTranscript('not to be seen');
      rig.recordings[_a.item] = _Rig.recording('a', mayBeKept: false);
      expect(rig.stateOf(_a), TranscriptionState.none);
      rig.transcription.transcribe(_a);
      await rig.device!.last.say(_heard('said once'));
      expect(rig.stateOf(_a), isA<TranscriptionState$Done>());
      expect(rig.store.kept[_keyA]!.text, 'not to be seen');
    });

    for (final isAsync in [false, true]) {
      test('a store that fails (${isAsync ? 'later' : 'at once'}) costs only '
          'the keeping', () async {
        final diagnostics = RecordingDiagnostics.install();
        final rig = _Rig(
          store: FakeTranscriptStore(isAsync: isAsync)
            ..failure = Exception('disk'),
        )..transcription.transcribe(_a);
        await pumpEventQueue();
        await rig.device!.last.say(_heard('one'));
        await pumpEventQueue();
        expect(rig.stateOf(_a), isA<TranscriptionState$Done>());
        expect(
          {for (final event in diagnostics.events) event.op},
          {ClipTranscriptionOp.keptUnread, ClipTranscriptionOp.notKept},
        );
      });
    }
  });

  test('the end stops what runs, and nothing comes after', () async {
    final rig = _Rig()..transcription.transcribe(_a);
    final state = rig.transcription.stateOf(_a);
    rig.transcription.dispose();
    expect(rig.device!.last.isLetGo, isTrue);
    await rig.device!.last.say(_heard('late'));
    expect(state.value, TranscriptionState.pending);
    rig.device!.refusal = const SpeechFailure.unavailable();
  });
}
