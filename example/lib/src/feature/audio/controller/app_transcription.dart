import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/audio/data/kept_transcripts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser.dart';
import 'package:chat_ui/chat_ui.dart' show TranscriptionRoutePolicy;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart'
    show Uint8List, ValueListenable, VoidCallback;
import 'package:l/l.dart';
import 'package:listen/listen.dart' as listen;
import 'package:mpx_core/mpx_core.dart' show SpeechPlace;

/// Finds an item of an open chat; null for one that is gone.
typedef TranscribedMedia = MediaItem? Function(int message, MediaItemId item);

/// The app's transcripts, of every chat: what a recogniser hears in the
/// voices and the round videos the user asks about.
///
/// Nothing leaves the device before [transcribe], which is a tap on the
/// item's button.
final class AppTranscription implements Transcription {
  /// Heard by [recogniser], over the files [read] gives; what was heard is in
  /// [kept]. Without a recogniser there is no access to any item.
  ///
  /// The recogniser is a server's: where the user's [route] leaves servers
  /// out, an item is not sent and its model is said to be missing.
  AppTranscription({
    required SpeechRecogniser? recogniser,
    required KeptTranscripts kept,
    required Future<Uint8List?> Function(ContentKey key) read,
    ValueListenable<TranscriptionRoutePolicy>? route,
  }) : _recogniser = recogniser,
       _kept = kept,
       _read = read,
       _route = route,
       _$access = listen.ValueNotifier(
         recogniser == null
             ? TranscriptionAccess.hidden
             : TranscriptionAccess.allowed,
       );

  final SpeechRecogniser? _recogniser;
  final KeptTranscripts _kept;
  final Future<Uint8List?> Function(ContentKey key) _read;
  final ValueListenable<TranscriptionRoutePolicy>? _route;
  final listen.ValueNotifier<TranscriptionAccess> _$access;

  final TranscriptionBoard _board = TranscriptionBoard();
  // The chats that are open, the last opened last: one may be open twice.
  final List<(CachedChatId, TranscribedMedia)> _$chats = [];
  final Map<TranscribedItem, TranscriptionRun> _$runs = {};
  final Map<TranscribedItem, StreamSubscription<HeardSpeech>> _$heard = {};
  // The items whose kept transcript was looked for.
  final Set<TranscribedItem> _$sought = {};
  bool _$disposed = false;

  /// Whether anything can be transcribed here.
  bool get isOn => _recogniser != null;

  /// What the app's rules say of every item; nothing without a recogniser.
  set access(TranscriptionAccess access) {
    if (isOn) _$access.value = access;
  }

  /// Lets the items of [chat] be asked about, [mediaOf] finding each; the
  /// answer closes it. A request goes on without its chat.
  VoidCallback open(CachedChatId chat, TranscribedMedia mediaOf) {
    final opened = (chat, mediaOf);
    _$chats.add(opened);
    return () => _$chats.remove(opened);
  }

  @override
  listen.ValueListenable<TranscriptionAccess> accessTo(TranscribedItem item) =>
      _$access;

  @override
  listen.ValueListenable<TranscriptionState> stateOf(TranscribedItem item) {
    // Sought once, before anyone watches the state: a row reads it as it is
    // built, and may not be told of a change then.
    if (isOn && !_$disposed && _$sought.add(item)) {
      if (_kept.isLoaded) {
        _restore(item);
      } else {
        unawaited(_kept.load().then((_) => _restore(item)));
      }
    }
    return _board.stateOf(item);
  }

  void _restore(TranscribedItem item) {
    if (_$disposed || _$runs.containsKey(item)) return;
    if (_mediaOf(item) case final media?) {
      if (_kept.of(media.descriptor.key) case final kept?) {
        _board.restore(item, kept.text, words: kept.words);
      }
    }
  }

  @override
  void transcribe(TranscribedItem item, {TranscribedLanguage? language}) {
    if (_$disposed) return;
    if (_$access.value.refusal case final reason?) {
      _board.refuse(item, reason, asked: language);
      return;
    }
    final recogniser = _recogniser;
    if (recogniser == null) return;
    final run = _board.start(item, language: language);
    if (run == null) return;
    if (!(_route?.value.places.contains(SpeechPlace.server) ?? true)) {
      run.fail(TranscriptionFailure.modelMissing, language: language);
      return;
    }
    final media = _mediaOf(item);
    if (media == null) {
      run.fail(TranscriptionFailure.mediaMissing);
      return;
    }
    _$runs[item] = run;
    if (_kept.isLoaded) {
      _hear(run, media, recogniser, language);
    } else {
      unawaited(
        _kept.load().then((_) => _hear(run, media, recogniser, language)),
      );
    }
  }

  void _hear(
    TranscriptionRun run,
    MediaItem media,
    SpeechRecogniser by,
    TranscribedLanguage? language,
  ) {
    final item = run.item;
    // Cancelled while what was kept was read.
    if (!identical(_$runs[item], run)) return;
    final key = media.descriptor.key;
    // One asked for in a language is heard again.
    if (language == null) {
      if (_kept.of(key) case final kept?) {
        _$runs.remove(item);
        run.hear(kept.text, isFinal: true, words: kept.words);
        return;
      }
    }
    _$heard[item] = by
        .hear(
          SpokenRecording(
            read: () => _read(key),
            mimeType:
                media.descriptor.mimeType ??
                (media.kind == MediaItemKind.round ? 'video/mp4' : 'audio/ogg'),
            language: language,
          ),
        )
        .listen(
          (speech) {
            if (speech.isFinal) {
              _forget(item);
              unawaited(_kept.keep(key, speech));
            }
            run.hear(
              speech.text,
              isFinal: speech.isFinal,
              words: speech.words,
              language: speech.language ?? language,
            );
          },
          onError: (Object error, StackTrace stackTrace) {
            _forget(item);
            l.w('A recording was not transcribed: $error', stackTrace);
            run.fail(switch (error) {
              SpeechException(:final reason) => reason,
              _ => TranscriptionFailure.other,
            });
          },
          // One that ends without a last word heard nothing to the end.
          onDone: () {
            if (!identical(_$runs[item], run)) return;
            _forget(item);
            run.fail(TranscriptionFailure.other);
          },
        );
  }

  void _forget(TranscribedItem item) {
    _$runs.remove(item);
    _$heard.remove(item);
  }

  @override
  void cancel(TranscribedItem item) {
    if (!_board.cancel(item)) return;
    _$runs.remove(item);
    unawaited(_$heard.remove(item)?.cancel());
  }

  MediaItem? _mediaOf(TranscribedItem item) {
    for (final (chat, mediaOf) in _$chats.reversed) {
      if (chat != item.chat) continue;
      if (mediaOf(item.message, item.item) case final media?) return media;
    }
    return null;
  }

  /// Stops every request, and closes the recogniser.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    for (final heard in _$heard.values) {
      unawaited(heard.cancel());
    }
    _$heard.clear();
    _$runs.clear();
    _$chats.clear();
    _recogniser?.close();
    _board.dispose();
    _$access.dispose();
  }
}
