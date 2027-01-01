import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:l/l.dart';
import 'package:mpx_core/mpx_core.dart';

/// How the service is told the language of a recording.
@immutable
sealed class DeepgramLanguage {
  const DeepgramLanguage._();

  /// In [code], such as `ru`, whatever is spoken.
  const factory DeepgramLanguage.only(String code) = DeepgramLanguage$Only;

  /// In the one of [among] it is found to be in.
  const factory DeepgramLanguage.detected(List<String> among) =
      DeepgramLanguage$Detected;
}

/// See [DeepgramLanguage.only].
final class DeepgramLanguage$Only extends DeepgramLanguage {
  /// See [DeepgramLanguage.only].
  const DeepgramLanguage$Only(this.code) : super._();

  /// The language.
  final String code;
}

/// See [DeepgramLanguage.detected].
final class DeepgramLanguage$Detected extends DeepgramLanguage {
  /// See [DeepgramLanguage.detected].
  const DeepgramLanguage$Detected(this.among) : super._();

  /// The languages it is chosen from.
  final List<String> among;
}

/// Hears recordings with Deepgram's API for whole files: the sound of a message
/// leaves the device for a third party.
///
/// The file goes as it is: the service reads Ogg with Opus and MP4 by
/// themselves, so nothing is decoded here. It answers once, with the whole
/// text and when each word is said.
///
/// **For the example only.** Whoever has the app has the key. A product sends
/// the recording to its own server, and the server asks the service.
final class ClipRecogniser$Deepgram implements ClipRecogniser {
  /// Asks with [key] through [client], which [close] closes. [model] is the
  /// service's name of one.
  ClipRecogniser$Deepgram({
    required String key,
    required http.Client client,
    this.language = const DeepgramLanguage.detected(['en', 'ru']),
    this.model = 'nova-3',
    this.patience = const Duration(minutes: 2),
  }) : _key = key,
       _client = client;

  final String _key;
  final http.Client _client;

  /// The language heard.
  final DeepgramLanguage language;

  /// The service's model.
  final String model;

  /// How long an answer is waited for.
  final Duration patience;

  /// The service takes every file, as far as is known before it has it.
  @override
  SpeechFailure? refusalOf(SpokenClip clip) => null;

  @override
  Listenable get refusals => const _Never();

  @override
  Stream<ClipHearing> hear(SpokenClip clip, {SpokenLanguage? language}) {
    final dropped = Completer<void>();
    late final StreamController<ClipHearing> heard;
    void tell(ClipHearing hearing) {
      if (!dropped.isCompleted) heard.add(hearing);
    }

    heard = StreamController(
      onListen: () async {
        tell(const ClipHearing.hearing());
        try {
          final speech = await _ask(clip, language, dropped.future);
          tell(
            speech.text.isEmpty
                ? const ClipHearing.failed(SpeechFailure.noSpeech())
                : ClipHearing.heard(speech),
          );
        } on _NotHeard catch (error) {
          tell(ClipHearing.failed(error.reason));
        }
        if (!dropped.isCompleted) await heard.close();
      },
      onCancel: () {
        if (!dropped.isCompleted) dropped.complete();
      },
    );
    return heard.stream;
  }

  Future<HeardClip> _ask(
    SpokenClip clip,
    SpokenLanguage? language,
    Future<void> dropped,
  ) async {
    final file = await _read(clip);
    // Stopped by the user, or after too long a wait.
    final stopped = Completer<void>();
    unawaited(dropped.then((_) => _complete(stopped)));
    final wait = Timer(patience, () => _complete(stopped));
    try {
      final request =
          http.AbortableRequest(
              'POST',
              _address(language?.tag),
              abortTrigger: stopped.future,
            )
            ..headers.addAll({
              'Authorization': 'Token $_key',
              'Content-Type': clip.mimeType,
            })
            ..bodyBytes = file;
      final answer = await Future.any([
        _client.send(request).then(http.Response.fromStream),
        stopped.future.then((_) => throw http.RequestAbortedException()),
      ]);
      if (answer.statusCode != 200) {
        throw _NotHeard(_reasonOf(answer.statusCode));
      }
      final (:text, language: told) = await _speechOf(answer.bodyBytes);
      return HeardClip(
        text: text,
        language: language ?? told,
        writer: SpeechWriter(
          place: SpeechPlace.server,
          name: 'deepgram-$model',
        ),
      );
    } on http.ClientException {
      // Its words may name the address, and nothing more is known from them.
      throw const _NotHeard(SpeechFailure.unreachable());
    } finally {
      wait.cancel();
    }
  }

  static void _complete(Completer<void> completer) {
    if (!completer.isCompleted) completer.complete();
  }

  static Future<Uint8List> _read(SpokenClip clip) async {
    ClipFile? file;
    try {
      file = await clip.open();
      return await file.read();
    } on Object catch (error, stackTrace) {
      // Its words may name the file.
      l.w('A recording did not open: ${error.runtimeType}', stackTrace);
      throw const _NotHeard(SpeechFailure.unreachable());
    } finally {
      await file?.release();
    }
  }

  Uri _address(String? asked) => Uri.https('api.deepgram.com', '/v1/listen', {
    'model': model,
    ...switch ((asked, language)) {
      (final code?, _) ||
      (null, DeepgramLanguage$Only(:final code)) => {'language': code},
      (null, DeepgramLanguage$Detected(:final among)) => {
        'detect_language': among,
      },
    },
    'smart_format': 'true',
    // The recording is not kept to train models on.
    'mip_opt_out': 'true',
  });

  // 413 and 504 are a file too large and one that took too long to hear. A
  // key refused or a balance spent is nothing the user can do about.
  static SpeechFailure _reasonOf(int status) => switch (status) {
    413 || 504 => const SpeechFailure.tooLong(),
    429 => const SpeechFailure.tooMany(),
    408 || >= 500 => const SpeechFailure.unreachable(),
    _ => SpeechFailure.failed('the service answered $status'),
  };

  // An answer over this many bytes (some minutes of speech) is read off the
  // main isolate.
  static const int _largeAnswer = 64 * 1024;

  static Future<_Speech> _speechOf(Uint8List answer) async {
    try {
      return answer.length < _largeAnswer
          ? _parse(answer)
          : await compute(_parse, answer, debugLabel: 'a transcript');
    } on Object catch (error) {
      // The error may quote what was said.
      throw _NotHeard(
        SpeechFailure.failed('the answer did not read: ${error.runtimeType}'),
      );
    }
  }

  static _Speech _parse(Uint8List answer) {
    if (_json.convert(answer) case {
      'results': {
        'channels': [
          {
                'alternatives': [
                  {
                    'transcript': final String text,
                    'words': final List<Object?> words,
                  },
                  ...,
                ],
              } &&
              final Map<String, Object?> channel,
          ...,
        ],
      },
    }) {
      return (
        text: _placed(words, text),
        language: switch (channel['detected_language']) {
          final String tag => SpokenLanguage(tag),
          _ => null,
        },
      );
    }
    throw const FormatException('No transcript in the answer');
  }

  static final Converter<List<int>, Object?> _json = utf8.decoder.fuse(
    json.decoder,
  );

  // [text] cut into its words. What it writes in another way than it was heard
  // (a number in digits) is one piece, from the first word of it to the last.
  static SpokenText _placed(List<Object?> words, String text) {
    final placed = <SpokenWord>[];
    var after = 0;
    ({Duration from, Duration to})? unfound;
    void cut(int end, ({Duration from, Duration to}) time) {
      placed.add(
        SpokenWord(text.substring(after, end), start: time.from, end: time.to),
      );
      after = end;
    }

    for (final word in words) {
      if (word case {
        'start': final num from,
        'end': final num to,
        'word': final String plain,
      }) {
        final time = (from: _at(from), to: _at(to));
        final written = switch (word['punctuated_word']) {
          final String written => written,
          _ => plain,
        };
        final start = text.indexOf(written, after);
        if (written.isEmpty || start < 0) {
          unfound = (from: unfound?.from ?? time.from, to: time.to);
          continue;
        }
        final between = text.substring(after, start).trimRight();
        if (between.isNotEmpty) cut(after + between.length, unfound ?? time);
        unfound = null;
        cut(start + written.length, time);
      }
    }
    if (placed.isEmpty) return SpokenText.untimed(text);
    if (after < text.length) {
      cut(text.length, unfound ?? (from: placed.last.end, to: placed.last.end));
    }
    return SpokenText(List.unmodifiable(placed));
  }

  static Duration _at(num seconds) =>
      Duration(milliseconds: (seconds * 1000).round());

  /// Lets go of the client. Idempotent.
  void close() => _client.close();
}

/// What the service answers.
typedef _Speech = ({SpokenText text, SpokenLanguage? language});

/// What ended a request.
final class _NotHeard implements Exception {
  const _NotHeard(this.reason);

  final SpeechFailure reason;
}

/// Says nothing: the service is there from the start to the end.
final class _Never implements Listenable {
  const _Never();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
