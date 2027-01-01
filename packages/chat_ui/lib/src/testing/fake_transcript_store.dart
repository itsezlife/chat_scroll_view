import 'dart:async';

import 'package:chat_ui/src/transcription/transcript_store.dart';
import 'package:content_model/content_model.dart' show ContentKey;

/// A [TranscriptStore] in memory: what is [kept] of each recording.
final class FakeTranscriptStore implements TranscriptStore {
  /// A store that answers at once, or after a turn of the event loop.
  FakeTranscriptStore({this.isAsync = false});

  /// Whether a read is answered later, as from a disk.
  bool isAsync;

  /// What is kept.
  final Map<ContentKey, KeptTranscript> kept = {};

  /// What every call throws, while set.
  Exception? failure;

  @override
  FutureOr<KeptTranscript?> read(ContentKey key) {
    if (isAsync) return Future(() => _read(key));
    return _read(key);
  }

  KeptTranscript? _read(ContentKey key) {
    if (failure case final failure?) throw failure;
    return kept[key];
  }

  @override
  Future<void> keep(ContentKey key, KeptTranscript transcript) async {
    if (failure case final failure?) throw failure;
    kept[key] = transcript;
  }
}
