/// The app's transcripts over a recogniser.
///
/// **Seam:** `AppTranscription`: the seam's contract over a recogniser the
/// test answers for, then the whole way over a fake HTTP client.
library;

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_transcription.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/kept_transcripts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser_deepgram.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/transcription_composition.dart';
import 'package:chat_ui/chat_ui.dart' show TranscriptionRoutePolicy;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../support/deepgram_answers.dart';
import '../../../support/speech_recogniser_fake.dart';

void main() {
  const chat = CachedChatId('chat');
  TranscribedItem item(String name, {int message = 1}) =>
      (chat: chat, message: message, item: MediaItemId(name));

  MediaItem voice(String name, {String? file}) => MediaItem(
    id: MediaItemId(name),
    kind: MediaItemKind.voice,
    descriptor: ContentDescriptor(
      key: ContentKey.document(file ?? name),
      mimeType: 'audio/ogg',
    ),
  );

  Future<AppTranscription> over(
    SpeechRecogniser? recogniser, {
    KeyValueStore? storage,
    TranscribedMedia? mediaOf,
    ValueListenable<TranscriptionRoutePolicy>? route,
  }) async {
    final kept = KeptTranscripts(
      storage: storage ?? FakeKeyValueStore(),
      account: AccountCacheOwner.demo,
    );
    final transcription = AppTranscription(
      recogniser: recogniser,
      kept: kept,
      read: (key) async => Uint8List.fromList([1, 2, 3]),
      route: route,
    );
    addTearDown(transcription.dispose);
    transcription.open(
      chat,
      mediaOf ?? (_, id) => voice((id as MediaItemId$Host).value),
    );
    await kept.load();
    return transcription;
  }

  TranscriptionContract.run(() async {
    final recogniser = SpeechRecogniser$Fake();
    final transcription = await over(recogniser);
    return TranscriptionHarness(
      transcription: transcription,
      item: item('a'),
      other: item('b'),
      setAccess: (_, access) => transcription.access = access,
      hear: (_, text, {required isFinal, words = const [], language}) =>
          recogniser.answer(
            text,
            isFinal: isFinal,
            words: words,
            language: language,
          ),
      fail: (_, reason, {language}) => recogniser.refuse(reason),
      // A service needs no model, and names no language in a failure.
      download: null,
      requests: () => recogniser.languages,
    );
  });

  test('without a recogniser there is no access', () async {
    final transcription = await over(null);
    expect(transcription.isOn, isFalse);
    expect(transcription.accessTo(item('a')).value, TranscriptionAccess.hidden);
    transcription.transcribe(item('a'));
    expect(
      transcription.stateOf(item('a')).value,
      const TranscriptionState.failed(TranscriptionFailure.hidden),
    );
  });

  test('on this device alone, nothing goes to the server: the model of the '
      'language is missing', () async {
    final recogniser = SpeechRecogniser$Fake();
    final route = ValueNotifier(TranscriptionRoutePolicy.device);
    final transcription = await over(recogniser, route: route);
    const uzbek = TranscribedLanguage('uz');
    transcription.transcribe(item('a'), language: uzbek);
    expect(
      transcription.stateOf(item('a')).value,
      const TranscriptionState.failed(
        TranscriptionFailure.modelMissing,
        language: uzbek,
      ),
    );
    expect(recogniser.languages, isEmpty);

    // The server allowed again, the same tap asks it.
    route.value = TranscriptionRoutePolicy.serverThenDevice;
    transcription.transcribe(item('a'));
    await pumpEventQueue();
    expect(recogniser.languages, hasLength(1));
  });

  test('a build with a key has a recogniser, one without has none', () {
    expect(TranscriptionComposition.recogniser(const AppConfig()), isNull);
    final recogniser = TranscriptionComposition.recogniser(
      const AppConfig(speechKey: 'the-key'),
    );
    addTearDown(() => recogniser?.close());
    expect(recogniser, isNotNull);
  });

  test('a cancelled request is stopped', () async {
    final recogniser = SpeechRecogniser$Fake();
    final transcription = await over(recogniser);
    transcription.transcribe(item('a'));
    expect(recogniser.stopped, 0);
    transcription.cancel(item('a'));
    await pumpEventQueue();
    expect(recogniser.stopped, 1);
    expect(transcription.stateOf(item('a')).value, TranscriptionState.none);
  });

  test('one kept is there after a restart, and nothing is asked', () async {
    final storage = FakeKeyValueStore();
    final recogniser = SpeechRecogniser$Fake();
    final first = await over(recogniser, storage: storage)
      ..transcribe(item('a'));
    await recogniser.answer('Привет', isFinal: true);
    expect(
      first.stateOf(item('a')).value,
      const TranscriptionState.done('Привет'),
    );
    await pumpEventQueue();

    final next = SpeechRecogniser$Fake();
    final after = await over(next, storage: storage);
    expect(
      after.stateOf(item('a')).value,
      const TranscriptionState.done('Привет'),
    );
    after.transcribe(item('a'));
    expect(next.asked, 0);
  });

  test('a row shown before what was kept is read has it once it is', () async {
    final storage = FakeKeyValueStore();
    final recogniser = SpeechRecogniser$Fake();
    (await over(recogniser, storage: storage)).transcribe(item('a'));
    await recogniser.answer('Привет', isFinal: true);
    await pumpEventQueue();

    final next = SpeechRecogniser$Fake();
    final kept = KeptTranscripts(
      storage: storage,
      account: AccountCacheOwner.demo,
    );
    final early = AppTranscription(
      recogniser: next,
      kept: kept,
      read: (_) async => null,
    )..open(chat, (_, id) => voice((id as MediaItemId$Host).value));
    addTearDown(early.dispose);
    final state = early.stateOf(item('a'));
    expect(state.value, TranscriptionState.none);
    early
      ..transcribe(item('a'))
      ..transcribe(item('b'));
    await pumpEventQueue();
    expect(state.value, const TranscriptionState.done('Привет'));
    expect(next.asked, 1, reason: 'the other one, which was not kept');
  });

  test(
    'the same recording in another message is not asked for again',
    () async {
      final recogniser = SpeechRecogniser$Fake();
      final transcription = await over(
        recogniser,
        mediaOf: (_, id) =>
            voice((id as MediaItemId$Host).value, file: 'the same'),
      );
      final forwarded = transcription.stateOf(item('b', message: 2));
      transcription.transcribe(item('a'));
      await recogniser.answer('Привет', isFinal: true);
      await pumpEventQueue();

      transcription.transcribe(item('b', message: 2));
      await pumpEventQueue();
      expect(forwarded.value, const TranscriptionState.done('Привет'));
      expect(recogniser.asked, 1);
    },
  );

  test('an item that is gone has no recording', () async {
    final recogniser = SpeechRecogniser$Fake();
    final transcription = await over(recogniser, mediaOf: (_, _) => null)
      ..transcribe(item('a'));
    await pumpEventQueue();
    expect(
      transcription.stateOf(item('a')).value,
      const TranscriptionState.failed(TranscriptionFailure.mediaMissing),
    );
    expect(recogniser.asked, 0);
  });

  test('a request goes on after its chat is closed', () async {
    final recogniser = SpeechRecogniser$Fake();
    final transcription = await over(recogniser);
    const other = CachedChatId('other');
    const there = (chat: other, message: 1, item: MediaItemId('a'));
    final close = transcription.open(other, (_, _) => voice('there'));
    transcription.transcribe(there);
    close();
    await recogniser.answer('heard', isFinal: true);
    expect(
      transcription.stateOf(there).value,
      const TranscriptionState.done('heard'),
    );
  });

  test('over the service: asked once, heard with its words; a failure is '
      'its state', () async {
    var status = 429;
    final sent = <http.Request>[];
    final transcription = await over(
      SpeechRecogniser$Deepgram(
        key: 'the-key',
        client: MockClient((request) async {
          sent.add(request);
          return status == 200
              ? DeepgramAnswers.heard('Привет', const [('Привет', 0.5)])
              : DeepgramAnswers.refused(status);
        }),
      ),
    );
    expect(transcription.isOn, isTrue);
    final state = transcription.stateOf(item('a'));
    expect(sent, isEmpty, reason: 'nothing goes before a tap');

    transcription.transcribe(item('a'));
    await pumpEventQueue();
    expect(
      state.value,
      const TranscriptionState.failed(TranscriptionFailure.tooMany),
    );

    status = 200;
    transcription.transcribe(item('a'));
    await pumpEventQueue();
    expect(
      state.value,
      const TranscriptionState.done(
        'Привет',
        words: [
          TranscribedWord(start: 0, end: 6, from: Duration(milliseconds: 500)),
        ],
      ),
    );
    expect(sent, hasLength(2));
  });
}
