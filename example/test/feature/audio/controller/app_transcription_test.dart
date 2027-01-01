/// The app's transcripts: which recording an item of an open chat is, and who
/// hears it.
///
/// **Seam:** `AppTranscription` over recognisers the test answers for, then the
/// whole way to the service over a fake HTTP client.
library;

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_transcription.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/clip_recogniser_deepgram.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/transcription_composition.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/deepgram_answers.dart';
import '../../../support/heard_clips.dart';

void main() {
  const chat = CachedChatId('chat');
  const key = ContentKey.document('file');
  const item = (chat: chat, message: 1, item: MediaItemId('a'));

  late FakeClipRecogniser device;
  late FakeClipRecogniser server;
  late FakeTranscriptStore store;
  late ValueNotifier<TranscriptionRoutePolicy> route;

  setUp(() {
    device = FakeClipRecogniser(holds: true);
    server = FakeClipRecogniser(holds: true);
    store = FakeTranscriptStore();
    route = ValueNotifier(TranscriptionRoutePolicy.device);
    addTearDown(route.dispose);
  });

  MediaItem media({
    MediaItemKind kind = MediaItemKind.voice,
    MediaLifetime lifetime = MediaLifetime.none,
    String? mimeType,
  }) => MediaItem(
    id: const MediaItemId('a'),
    kind: kind,
    lifetime: lifetime,
    descriptor: ContentDescriptor(
      key: key,
      mimeType: mimeType,
      duration: const Duration(seconds: 4),
    ),
  );

  AppTranscription over({ClipRecogniser? onServer}) {
    final transcription = AppTranscription(
      device: device,
      server: onServer ?? server,
      route: route,
      store: store,
      lend: (key) async => ClipFile.bytes(Uint8List.fromList([1, 2, 3])),
    );
    addTearDown(transcription.dispose);
    return transcription;
  }

  test('a recording is described as its message has it', () async {
    final transcription = over()
      ..open(
        chat,
        (_, _) => (item: media(), caption: 'from the harbour'),
        isSecret: false,
        title: 'Ada',
      );
    transcription.transcripts.transcribe(item);
    await pumpEventQueue();

    final clip = device.last.clip;
    expect(clip.mimeType, 'audio/ogg');
    expect(clip.duration, const Duration(seconds: 4));
    expect(
      clip.context,
      const SpeechContext(title: 'Ada', caption: 'from the harbour'),
    );
    expect(await (await clip.open()).read(), [1, 2, 3]);

    await device.last.tell(HeardClips.heard('Hello there'));
    expect(
      transcription.transcripts.stateOf(item).value,
      isA<TranscriptionState$Done>().having(
        (done) => done.text,
        'text',
        'Hello there',
      ),
    );
    expect((await store.read(key))?.text, 'Hello there');
  });

  test('a round video is a film, unless its file says what it is', () async {
    for (final (mimeType, expected) in const [
      (null, 'video/mp4'),
      ('video/webm', 'video/webm'),
    ]) {
      final transcription = over()
        ..open(
          chat,
          (_, _) => (
            item: media(kind: MediaItemKind.round, mimeType: mimeType),
            caption: '',
          ),
          isSecret: false,
        );
      transcription.transcripts.transcribe(item);
      await pumpEventQueue();
      expect(device.last.clip.mimeType, expected);
    }
  });

  test('the words of what is heard once are not kept', () async {
    final transcription = over()
      ..open(
        chat,
        (_, _) => (item: media(lifetime: MediaLifetime.once), caption: ''),
        isSecret: false,
      );
    transcription.transcripts.transcribe(item);
    await pumpEventQueue();
    await device.last.tell(HeardClips.heard('Once'));
    await pumpEventQueue();
    expect(await store.read(key), isNull);
  });

  test('nothing is sent before the user says so, and nothing of a secret chat '
      'after', () async {
    final transcription = over();
    final close = transcription.open(
      chat,
      (_, _) => (item: media(), caption: ''),
      isSecret: false,
    );
    transcription.transcripts.transcribe(item);
    await pumpEventQueue();
    expect(server.listenings, isEmpty);
    transcription.transcripts.cancel(item);

    route.value = TranscriptionRoutePolicy.serverThenDevice;
    transcription.transcripts.transcribe(item);
    await pumpEventQueue();
    expect(server.listenings, hasLength(1));
    transcription.transcripts.cancel(item);
    close();

    transcription
      ..open(chat, (_, _) => (item: media(), caption: ''), isSecret: true)
      ..transcripts.transcribe(item);
    await pumpEventQueue();
    expect(server.listenings, hasLength(1));
    expect(device.listenings, hasLength(2));
  });

  test('a request goes on after its chat is closed', () async {
    final transcription = over();
    final close = transcription.open(
      chat,
      (_, _) => (item: media(), caption: ''),
      isSecret: false,
    );
    transcription.transcripts.transcribe(item);
    close();
    await pumpEventQueue();
    await device.last.tell(HeardClips.heard('heard'));
    expect(
      transcription.transcripts.stateOf(item).value,
      isA<TranscriptionState$Done>(),
    );
  });

  test('a build with a key has the service, one without has none', () {
    final teardowns = TeardownStack();
    addTearDown(teardowns.dispose);
    expect(
      TranscriptionComposition.server(const AppConfig(), teardowns),
      isNull,
    );
    expect(
      TranscriptionComposition.server(
        const AppConfig(speechKey: 'the-key'),
        teardowns,
      ),
      isNotNull,
    );
  });

  test('over the service: asked with a tap, and a failure is its state; asked '
      'again it is heard with its words', () async {
    var status = 429;
    final sent = <http.Request>[];
    final service = ClipRecogniser$Deepgram(
      key: 'the-key',
      client: MockClient((request) async {
        sent.add(request);
        return status == 200
            ? DeepgramAnswers.heard('Привет', const [('Привет', 0.5)])
            : DeepgramAnswers.refused(status);
      }),
    );
    addTearDown(service.close);
    route.value = TranscriptionRoutePolicy.serverThenDevice;
    final transcription = over(onServer: service)
      ..open(chat, (_, _) => (item: media(), caption: ''), isSecret: false);
    final state = transcription.transcripts.stateOf(item);
    await pumpEventQueue();
    expect(sent, isEmpty, reason: 'nothing goes before a tap');

    transcription.transcripts.transcribe(item);
    await pumpEventQueue();
    expect(
      state.value,
      const TranscriptionState.failed(TranscriptionFailure.tooMany),
    );

    status = 200;
    transcription.transcripts.transcribe(item);
    await pumpEventQueue();
    expect(
      state.value,
      const TranscriptionState.done(
        'Привет',
        words: [
          TranscribedWord(
            start: 0,
            end: 6,
            from: Duration(milliseconds: 500),
            to: Duration(milliseconds: 800),
          ),
        ],
        language: TranscribedLanguage('ru'),
      ),
    );
    expect(sent, hasLength(2));
    expect(device.listenings, isEmpty);
  });
}
