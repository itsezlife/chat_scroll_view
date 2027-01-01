/// The recogniser over the service's API: what it sends, and what it makes of
/// each answer.
///
/// **Seam:** `ClipRecogniser$Deepgram` over a fake HTTP client; nothing is
/// sent.
library;

import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/audio/data/clip_recogniser_deepgram.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/deepgram_answers.dart';

void main() {
  const key = 'the-key';
  late List<http.Request> sent;

  ClipRecogniser$Deepgram over(
    FutureOr<http.Response> Function(http.Request request) answer, {
    DeepgramLanguage language = const DeepgramLanguage.detected(['en', 'ru']),
    Duration patience = const Duration(seconds: 30),
  }) {
    sent = [];
    final recogniser = ClipRecogniser$Deepgram(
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

  SpokenClip voice([Uint8List? bytes]) => SpokenClip(
    key: 'voice',
    mimeType: 'audio/ogg',
    open: () async => ClipFile.bytes(bytes ?? Uint8List.fromList([1, 2, 3])),
  );

  Future<SpeechFailure> failureOf(Stream<ClipHearing> heard) async {
    final reason = (await heard.last as ClipHearing$Failed).reason;
    if (reason case SpeechFailure$Failed(:final cause)) {
      expect('$cause', isNot(contains(key)));
    }
    return reason;
  }

  Future<HeardClip> speechOf(Stream<ClipHearing> heard) async =>
      (await heard.last as ClipHearing$Heard).speech;

  ClipRecogniserContract.run(
    () => ClipRecogniserHarness(
      recogniser: over(
        (request) => request.bodyBytes.isEmpty
            ? DeepgramAnswers.heard('', const [])
            : DeepgramAnswers.heard('Привет', const [('Привет', 0)]),
      ),
      spoken: Uint8List.fromList([1]),
      silent: Uint8List(0),
      language: const SpokenLanguage('ru'),
    ),
  );

  test('the file goes as it is, with its type; the answer is the text with '
      'its words', () async {
    final heard = await speechOf(
      over(
        (_) => DeepgramAnswers.heard('Привет, как дела?', const [
          ('Привет,', 0.24),
          ('как', 0.8),
          ('дела?', 1.12),
        ]),
      ).hear(voice()),
    );

    final request = sent.single;
    expect(request.method, 'POST');
    expect(request.url.host, 'api.deepgram.com');
    expect(request.url.path, '/v1/listen');
    expect(request.url.scheme, 'https');
    expect(request.headers['content-type'], 'audio/ogg');
    expect(request.headers['authorization'], 'Token $key');
    expect(request.bodyBytes, [1, 2, 3]);
    expect('${request.url}', isNot(contains(key)));

    expect(
      heard,
      const HeardClip(
        text: SpokenText([
          SpokenWord(
            'Привет,',
            start: Duration(milliseconds: 240),
            end: Duration(milliseconds: 540),
          ),
          SpokenWord(
            ' как',
            start: Duration(milliseconds: 800),
            end: Duration(milliseconds: 1100),
          ),
          SpokenWord(
            ' дела?',
            start: Duration(milliseconds: 1120),
            end: Duration(milliseconds: 1420),
          ),
        ]),
        language: SpokenLanguage('ru'),
        writer: SpeechWriter(
          place: SpeechPlace.server,
          name: 'deepgram-nova-3',
        ),
      ),
    );
  });

  test('words the text writes another way are one piece of it', () async {
    final heard = await speechOf(
      over(
        (_) => DeepgramAnswers.heard('At 21 again 7.', const [
          ('At', 0),
          ('twenty', 0.5),
          ('one', 0.7),
          ('again', 1),
          ('seven', 2),
        ]),
      ).hear(voice()),
    );

    expect(heard.text.text, 'At 21 again 7.');
    expect(heard.text.words, const [
      SpokenWord('At', start: Duration.zero, end: Duration(milliseconds: 300)),
      SpokenWord(
        ' 21',
        start: Duration(milliseconds: 500),
        end: Duration(seconds: 1),
      ),
      SpokenWord(
        ' again',
        start: Duration(seconds: 1),
        end: Duration(milliseconds: 1300),
      ),
      SpokenWord(
        ' 7.',
        start: Duration(seconds: 2),
        end: Duration(milliseconds: 2300),
      ),
    ]);
  });

  test('a text without its words is one without times', () async {
    final heard = await speechOf(
      over((_) => DeepgramAnswers.heard('Привет', const [])).hear(voice()),
    );
    expect(heard.text, SpokenText.untimed('Привет'));
  });

  test('the language is a setting: found among some, or one', () async {
    http.Response nothing(_) => DeepgramAnswers.heard('', const []);
    await over(nothing).hear(voice()).drain<void>();
    var query = sent.single.url.queryParametersAll;
    expect(query['detect_language'], ['en', 'ru']);
    expect(query, isNot(contains('language')));

    await over(
      nothing,
      language: const DeepgramLanguage.only('ru'),
    ).hear(voice()).drain<void>();
    query = sent.single.url.queryParametersAll;
    expect(query['language'], ['ru']);
    expect(query, isNot(contains('detect_language')));

    await over(
      nothing,
    ).hear(voice(), language: const SpokenLanguage('en')).drain<void>();
    query = sent.single.url.queryParametersAll;
    expect(query['language'], ['en']);
    expect(query, isNot(contains('detect_language')));
    // The recordings are nobody's to train on.
    expect(query['mip_opt_out'], ['true']);
  });

  test('each refusal of the service has its reason', () async {
    for (final (status, reason) in [
      (400, const SpeechFailure.failed()),
      (401, const SpeechFailure.failed()),
      (402, const SpeechFailure.failed()),
      (403, const SpeechFailure.failed()),
      (408, const SpeechFailure.unreachable()),
      (413, const SpeechFailure.tooLong()),
      (415, const SpeechFailure.failed()),
      (429, const SpeechFailure.tooMany()),
      (500, const SpeechFailure.unreachable()),
      (503, const SpeechFailure.unreachable()),
      (504, const SpeechFailure.tooLong()),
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
      const SpeechFailure.unreachable(),
    );
    expect(
      await failureOf(
        over(
          (_) => Completer<http.Response>().future,
          patience: const Duration(milliseconds: 10),
        ).hear(voice()),
      ),
      const SpeechFailure.unreachable(),
    );
  });

  test('an answer that does not read is another failure', () async {
    expect(
      await failureOf(over((_) => http.Response('<html>', 200)).hear(voice())),
      const SpeechFailure.failed(),
    );
    expect(
      await failureOf(
        over((_) => http.Response(jsonEncode({}), 200)).hear(voice()),
      ),
      const SpeechFailure.failed(),
    );
  });

  test('without the file nothing is sent', () async {
    expect(
      await failureOf(
        over((_) => fail('sent')).hear(
          SpokenClip(
            key: 'gone',
            mimeType: 'audio/ogg',
            open: () => Future.error(Exception('the server is away')),
          ),
        ),
      ),
      const SpeechFailure.unreachable(),
    );
    expect(sent, isEmpty);
  });

  test('letting it go stops the request', () async {
    final client = _Abortable();
    final heard = ClipRecogniser$Deepgram(key: key, client: client)
        .hear(voice())
        .listen((hearing) {
          if (hearing is! ClipHearing$Hearing) fail('heard');
        });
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
