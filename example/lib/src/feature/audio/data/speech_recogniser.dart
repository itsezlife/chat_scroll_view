import 'package:content_model/content_model.dart'
    show TranscribedLanguage, TranscribedWord, TranscriptionFailure;
import 'package:flutter/foundation.dart' show Uint8List, immutable;

/// Turns one recording's speech into text.
///
/// Behind it stands a service or the device; a host with another recogniser
/// writes this one class.
abstract interface class SpeechRecogniser {
  /// Asks for the text of [recording], once listened to; letting the stream
  /// go stops the request.
  ///
  /// Each event has the whole text so far, the last one
  /// [HeardSpeech.isFinal]. It fails with a [SpeechException] and with
  /// nothing else.
  Stream<HeardSpeech> hear(SpokenRecording recording);

  /// Lets go of what it asks through. Idempotent.
  void close();
}

/// A recording to be heard.
@immutable
final class SpokenRecording {
  /// The file [read] gives, of [mimeType].
  const SpokenRecording({
    required this.read,
    required this.mimeType,
    this.language,
  });

  /// Gives the whole file; null when there is none. Throws when it is not
  /// reached.
  final Future<Uint8List?> Function() read;

  /// What the file is, such as `audio/ogg`.
  final String mimeType;

  /// The language it is to be heard in; null leaves that to the recogniser.
  final TranscribedLanguage? language;
}

/// What was heard so far.
@immutable
final class HeardSpeech {
  /// Heard [text], in all when [isFinal].
  const HeardSpeech(
    this.text, {
    this.words = const [],
    this.isFinal = false,
    this.language,
  });

  /// The whole of it; empty when nothing was recognised.
  final String text;

  /// When its words are said, where the recogniser tells.
  final List<TranscribedWord> words;

  /// Whether no more comes.
  final bool isFinal;

  /// The language it was heard in, where the recogniser tells.
  final TranscribedLanguage? language;
}

/// Why a recording was not heard.
final class SpeechException implements Exception {
  /// Not heard for [reason]; [detail] is for a log and holds neither speech
  /// nor a key.
  const SpeechException(this.reason, [this.detail = '']);

  /// What the user is told.
  final TranscriptionFailure reason;

  /// What the log is.
  final String detail;

  @override
  String toString() => 'SpeechException(${reason.name}, $detail)';
}
