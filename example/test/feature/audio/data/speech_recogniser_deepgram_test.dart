/// The recogniser over the service's API: what it sends, and what it makes of
/// each answer.
///
/// **Seam:** `SpeechRecogniser$Deepgram` over a fake HTTP client; nothing is
/// sent.
library;

import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser_deepgram.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../support/deepgram_answers.dart';

void main() {
  const key = 'the-key';
  late List<http.Request> sent;

  SpeechRecogniser$Deepgram over(
    FutureOr<http.Response> Function(http.Request request) answer, {
    SpeechLanguage language = const SpeechLanguage.detected(['en', 'ru']),
    Duration patience = const Duration(seconds: 30),
  }) {
    sent = [];
    final recogniser = SpeechRecogniser$Deepgram(
      key: key,
      language: language,
      patience: patience,
      client: MockClient((request) async {
        sent.add(request);
        return answer(request);
      }),
    );
    addTearDown(recogniser.close);
    return recogniser;
  }

  SpokenRecording voice([Uint8List? bytes]) => SpokenRecording(
    read: () async => bytes ?? Uint8List.fromList([1, 2, 3]),
    mimeType: 'audio/ogg',
  );

  Future<TranscriptionFailure> failureOf(Stream<HeardSpeech> heard) async {
    try {
      await heard.drain<void>();
    } on SpeechException catch (error) {
      expect('$error', isNot(contains(key)));
      return error.reason;
    }
    throw StateError('it was heard');
  }

  test('the file goes as it is, with its type; the answer is the text with '
      'its words', () async {
    final heard = await over(
      (_) => DeepgramAnswers.heard('Привет, как дела?', const [
        ('Привет,', 0.24),
        ('как', 0.8),
        ('дела?', 1.12),
      ]),
    ).hear(voice()).toList();

    final request = sent.single;
    expect(request.method, 'POST');
    expect(request.url.host, 'api.deepgram.com');
    expect(request.url.path, '/v1/listen');
    expect(request.url.scheme, 'https');
    expect(request.headers['content-type'], 'audio/ogg');
    expect(request.headers['authorization'], 'Token $key');
    expect(request.bodyBytes, [1, 2, 3]);
    expect('${request.url}', isNot(contains(key)));

    expect(heard, hasLength(1));
    expect(heard.single.isFinal, isTrue);
    expect(heard.single.text, 'Привет, как дела?');
    expect(heard.single.words, const [
      TranscribedWord(start: 0, end: 7, from: Duration(milliseconds: 240)),
      TranscribedWord(start: 8, end: 11, from: Duration(milliseconds: 800)),
      TranscribedWord(start: 12, end: 17, from: Duration(milliseconds: 1120)),
    ]);
  });

  test('a word the text writes another way has no place in it', () async {
    final heard = await over(
      (_) => DeepgramAnswers.heard('At 21 again', const [
        ('At', 0),
        ('twenty', 0.5),
        ('one', 0.7),
        ('again', 1),
      ]),
    ).hear(voice()).single;

    expect(heard.words, const [
      TranscribedWord(start: 0, end: 2, from: Duration.zero),
      TranscribedWord(start: 6, end: 11, from: Duration(seconds: 1)),
    ]);
  });

  test('the language is a setting: found among some, or one', () async {
    http.Response nothing(_) => DeepgramAnswers.heard('', const []);
    await over(nothing).hear(voice()).drain<void>();
    var query = sent.single.url.queryParametersAll;
    expect(query['detect_language'], ['en', 'ru']);
    expect(query, isNot(contains('language')));

    await over(
      nothing,
      language: const SpeechLanguage.only('ru'),
    ).hear(voice()).drain<void>();
    query = sent.single.url.queryParametersAll;
    expect(query['language'], ['ru']);
    expect(query, isNot(contains('detect_language')));
    // The recordings are nobody's to train on.
    expect(query['mip_opt_out'], ['true']);
  });

  test('nothing recognised is a final empty text', () async {
    final heard = await over(
      (_) => DeepgramAnswers.heard('', const []),
    ).hear(voice()).single;

    expect((heard.text, heard.isFinal), ('', true));
  });

  test('each refusal of the service has its reason', () async {
    for (final (status, reason) in [
      (400, TranscriptionFailure.other),
      (401, TranscriptionFailure.other),
      (402, TranscriptionFailure.other),
      (403, TranscriptionFailure.other),
      (408, TranscriptionFailure.unreachable),
      (413, TranscriptionFailure.tooLong),
      (415, TranscriptionFailure.other),
      (429, TranscriptionFailure.tooMany),
      (500, TranscriptionFailure.unreachable),
      (503, TranscriptionFailure.unreachable),
      (504, TranscriptionFailure.tooLong),
    ]) {
      expect(
        await failureOf(
          over((_) => DeepgramAnswers.refused(status)).hear(voice()),
        ),
        reason,
        reason: '$status',
      );
    }
  });

  test('no network, and no answer in time, are unreachable', () async {
    expect(
      await failureOf(
        over(
          (request) => throw http.ClientException('no route', request.url),
        ).hear(voice()),
      ),
      TranscriptionFailure.unreachable,
    );
    expect(
      await failureOf(
        over(
          (_) => Completer<http.Response>().future,
          patience: const Duration(milliseconds: 10),
        ).hear(voice()),
      ),
      TranscriptionFailure.unreachable,
    );
  });

  test('an answer that does not read is another failure', () async {
    expect(
      await failureOf(over((_) => http.Response('<html>', 200)).hear(voice())),
      TranscriptionFailure.other,
    );
    expect(
      await failureOf(
        over((_) => http.Response(jsonEncode({}), 200)).hear(voice()),
      ),
      TranscriptionFailure.other,
    );
  });

  test('without the file nothing is sent', () async {
    expect(
      await failureOf(
        over(
          (_) => fail('sent'),
        ).hear(SpokenRecording(read: () async => null, mimeType: 'audio/ogg')),
      ),
      TranscriptionFailure.mediaMissing,
    );
    expect(
      await failureOf(
        over((_) => fail('sent')).hear(
          SpokenRecording(
            read: () => Future.error(Exception('the server is away')),
            mimeType: 'audio/ogg',
          ),
        ),
      ),
      TranscriptionFailure.unreachable,
    );
    expect(sent, isEmpty);
  });

  test('letting it go stops the request', () async {
    final client = _Abortable();
    final heard = SpeechRecogniser$Deepgram(
      key: key,
      client: client,
    ).hear(voice()).listen((_) => fail('heard'));
    await pumpEventQueue();
    expect(client.request, isNotNull);
    expect(client.isAborted, isFalse);

    await heard.cancel();
    await pumpEventQueue();
    expect(client.isAborted, isTrue);
  });
}

/// A client whose one request ends only as it is stopped.
final class _Abortable extends http.BaseClient {
  http.BaseRequest? request;
  bool isAborted = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    this.request = request;
    if (request case http.Abortable(:final abortTrigger?)) {
      await abortTrigger;
      isAborted = true;
      throw http.RequestAbortedException(request.url);
    }
    return Completer<http.StreamedResponse>().future;
  }
}
