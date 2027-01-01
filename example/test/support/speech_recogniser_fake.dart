import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser.dart';
import 'package:content_model/content_model.dart'
    show TranscribedLanguage, TranscribedWord, TranscriptionFailure;

/// A recogniser the test answers for.
final class SpeechRecogniser$Fake implements SpeechRecogniser {
  // Closed by the answer that ends it.
  // ignore: close_sinks
  StreamController<HeardSpeech>? _$last;

  /// How often it was asked.
  int get asked => languages.length;

  /// The language of each request; null where none was named.
  final List<TranscribedLanguage?> languages = [];

  /// How many requests were let go before they ended.
  int stopped = 0;

  /// Answers the last request with [text]; one let go hears nothing.
  Future<void> answer(
    String text, {
    required bool isFinal,
    List<TranscribedWord> words = const [],
    TranscribedLanguage? language,
  }) async {
    final last = _$last;
    if (last == null || !last.hasListener) return;
    last.add(
      HeardSpeech(text, isFinal: isFinal, words: words, language: language),
    );
    if (isFinal) unawaited(last.close());
    await Future<void>.delayed(Duration.zero);
  }

  /// Fails the last request.
  Future<void> refuse(TranscriptionFailure reason) async {
    final last = _$last;
    if (last == null || !last.hasListener) return;
    last.addError(SpeechException(reason));
    unawaited(last.close());
    await Future<void>.delayed(Duration.zero);
  }

  @override
  Stream<HeardSpeech> hear(SpokenRecording recording) {
    languages.add(recording.language);
    // ignore: close_sinks
    late final StreamController<HeardSpeech> heard;
    heard = _$last = StreamController(
      onCancel: () {
        if (!heard.isClosed) stopped++;
      },
    );
    return heard.stream;
  }

  @override
  void close() {}
}
