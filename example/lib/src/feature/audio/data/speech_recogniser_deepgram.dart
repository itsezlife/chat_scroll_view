import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser.dart';
import 'package:content_model/content_model.dart'
    show TranscribedWord, TranscriptionFailure;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// In which language a recording is heard.
@immutable
sealed class SpeechLanguage {
  const SpeechLanguage._();

  /// In [code], such as `ru`, whatever is spoken.
  const factory SpeechLanguage.only(String code) = SpeechLanguage$Only;

  /// In the one of [among] it is found to be in.
  const factory SpeechLanguage.detected(List<String> among) =
      SpeechLanguage$Detected;
}

/// See [SpeechLanguage.only].
final class SpeechLanguage$Only extends SpeechLanguage {
  /// See [SpeechLanguage.only].
  const SpeechLanguage$Only(this.code) : super._();

  /// The language.
  final String code;
}

/// See [SpeechLanguage.detected].
final class SpeechLanguage$Detected extends SpeechLanguage {
  /// See [SpeechLanguage.detected].
  const SpeechLanguage$Detected(this.among) : super._();

  /// The languages it is chosen from.
  final List<String> among;
}

/// Hears recordings with Deepgram's API for whole files.
///
/// The file goes as it is: the service reads Ogg with Opus and MP4 by
/// themselves, so nothing is decoded here. It answers once, with the whole
/// text and when each word is said.
///
/// **For the example only.** Whoever has the app has [key]. A product sends
/// the recording to its own server, and the server asks the service.
final class SpeechRecogniser$Deepgram implements SpeechRecogniser {
  /// Asks with [key] through [client], which it closes. [model] is the
  /// service's name of one.
  SpeechRecogniser$Deepgram({
    required String key,
    required http.Client client,
    this.language = const SpeechLanguage.detected(['en', 'ru']),
    this.model = 'nova-3',
    this.patience = const Duration(minutes: 2),
  }) : _key = key,
       _client = client;

  final String _key;
  final http.Client _client;

  /// The language heard.
  final SpeechLanguage language;

  /// The service's model.
  final String model;

  /// How long an answer is waited for.
  final Duration patience;

  @override
  Stream<HeardSpeech> hear(SpokenRecording recording) {
    final dropped = Completer<void>();
    late final StreamController<HeardSpeech> heard;
    heard = StreamController(
      onListen: () async {
        try {
          final speech = await _ask(recording, dropped.future);
          if (!dropped.isCompleted) heard.add(speech);
        } on SpeechException catch (error, stackTrace) {
          if (!dropped.isCompleted) heard.addError(error, stackTrace);
        }
        if (!dropped.isCompleted) await heard.close();
      },
      onCancel: () {
        if (!dropped.isCompleted) dropped.complete();
      },
    );
    return heard.stream;
  }

  Future<HeardSpeech> _ask(
    SpokenRecording recording,
    Future<void> dropped,
  ) async {
    final file = await _read(recording);
    // Stopped by the user, or after too long a wait.
    final stopped = Completer<void>();
    unawaited(dropped.then((_) => _complete(stopped)));
    final wait = Timer(patience, () => _complete(stopped));
    try {
      final request =
          http.AbortableRequest(
              'POST',
              _address(recording.language?.tag),
              abortTrigger: stopped.future,
            )
            ..headers.addAll({
              'Authorization': 'Token $_key',
              'Content-Type': recording.mimeType,
            })
            ..bodyBytes = file;
      final answer = await Future.any([
        _client.send(request).then(http.Response.fromStream),
        stopped.future.then((_) => throw http.RequestAbortedException()),
      ]);
      if (answer.statusCode != 200) {
        throw SpeechException(
          _reasonOf(answer.statusCode),
          'the service answered ${answer.statusCode}',
        );
      }
      return await _speechOf(answer.bodyBytes);
    } on http.ClientException {
      // Its words may name the address, and nothing more is known from them.
      throw const SpeechException(
        TranscriptionFailure.unreachable,
        'the service was not reached',
      );
    } finally {
      wait.cancel();
    }
  }

  static void _complete(Completer<void> completer) {
    if (!completer.isCompleted) completer.complete();
  }

  static Future<Uint8List> _read(SpokenRecording recording) async {
    final Uint8List? file;
    try {
      file = await recording.read();
    } on Object catch (error) {
      throw SpeechException(
        TranscriptionFailure.unreachable,
        'the recording did not come: ${error.runtimeType}',
      );
    }
    if (file == null || file.isEmpty) {
      throw const SpeechException(
        TranscriptionFailure.mediaMissing,
        'there is no recording',
      );
    }
    return file;
  }

  Uri _address(String? asked) => Uri.https('api.deepgram.com', '/v1/listen', {
    'model': model,
    ...switch (asked == null ? language : SpeechLanguage.only(asked)) {
      SpeechLanguage$Only(:final code) => {'language': code},
      SpeechLanguage$Detected(:final among) => {'detect_language': among},
    },
    'smart_format': 'true',
    // The recording is not kept to train models on.
    'mip_opt_out': 'true',
  });

  // 413 and 504 are a file too large and one that took too long to hear. A
  // key refused or a balance spent is nothing the user can do about.
  static TranscriptionFailure _reasonOf(int status) => switch (status) {
    413 || 504 => TranscriptionFailure.tooLong,
    429 => TranscriptionFailure.tooMany,
    408 || >= 500 => TranscriptionFailure.unreachable,
    _ => TranscriptionFailure.other,
  };

  // An answer over this many bytes (some minutes of speech) is read off the
  // main isolate.
  static const int _largeAnswer = 64 * 1024;

  static Future<HeardSpeech> _speechOf(Uint8List answer) async {
    try {
      return answer.length < _largeAnswer
          ? _parse(answer)
          : await compute(_parse, answer, debugLabel: 'a transcript');
    } on Object catch (error) {
      throw SpeechException(
        TranscriptionFailure.other,
        'the answer did not read: ${error.runtimeType}',
      );
    }
  }

  static HeardSpeech _parse(Uint8List answer) {
    if (_json.convert(answer) case {
      'results': {
        'channels': [
          {'alternatives': [final Map<String, Object?> best, ...]},
          ...,
        ],
      },
    }) {
      if (best case {'transcript': final String text}) {
        return HeardSpeech(
          text,
          isFinal: true,
          words: switch (best['words']) {
            final List<Object?> words => _placed(words, text),
            _ => const [],
          },
        );
      }
    }
    throw const FormatException('No transcript in the answer');
  }

  static final Converter<List<int>, Object?> _json = utf8.decoder.fuse(
    json.decoder,
  );

  // Where each word stands in [text]. One the text writes another way (a
  // number in digits) has no place of its own and is left out.
  static List<TranscribedWord> _placed(List<Object?> words, String text) {
    final placed = <TranscribedWord>[];
    var after = 0;
    for (final word in words) {
      if (word case {'start': final num from, 'word': final String plain}) {
        final written = switch (word['punctuated_word']) {
          final String written => written,
          _ => plain,
        };
        final start = text.indexOf(written, after);
        if (written.isEmpty || start < 0) continue;
        after = start + written.length;
        placed.add(
          TranscribedWord(
            start: start,
            end: after,
            from: Duration(milliseconds: (from * 1000).round()),
          ),
        );
      }
    }
    return List.unmodifiable(placed);
  }

  @override
  void close() => _client.close();
}
