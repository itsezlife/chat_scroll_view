import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/media/media_item_id.dart';
import 'package:content_model/src/transcription/transcription_state.dart';
import 'package:listen/listen.dart';

/// Whether the user may have an item transcribed, as the host answers it from
/// its own rules (a plan, a trial, a group's level, a length limit).
enum TranscriptionAccess {
  /// Yes.
  allowed,

  /// Not now, and the user can do something about it.
  locked,

  /// No, and the user is not told of it.
  hidden,

  /// Not one this long.
  tooLong;

  /// Why an item with this access is not transcribed; null when it is.
  TranscriptionFailure? get refusal => switch (this) {
    allowed => null,
    locked => TranscriptionFailure.locked,
    hidden => TranscriptionFailure.hidden,
    tooLong => TranscriptionFailure.tooLong,
  };
}

/// The item a transcript is of: [item] of the message [message] in [chat].
typedef TranscribedItem = ({CachedChatId chat, int message, MediaItemId item});

/// What the user may have transcribed, to watch ([Transcription.accessTo]): an
/// implementation names it without a dependency of its own.
typedef WatchedTranscriptionAccess = ValueListenable<TranscriptionAccess>;

/// A transcript, to watch ([Transcription.stateOf]).
typedef WatchedTranscriptionState = ValueListenable<TranscriptionState>;

/// Turns the speech of a media item into text.
///
/// The host backs it with its recogniser, on a server or on the device, and
/// decides what it keeps between launches. The message, the message cache
/// and account sync carry no transcript.
///
/// ## State
///
/// Each item has one state ([stateOf]), the same for every surface that
/// watches it. A recogniser on the device may have to fetch a model first.
/// Text heard so far replaces the text before it. A failure carries a
/// [TranscriptionFailure], and [transcribe] asks again after one.
/// `TranscriptionBoard` keeps these rules for an implementation, and what it
/// answers for [accessTo].
abstract interface class Transcription {
  /// Whether the user may have [item] transcribed. It changes as the host's
  /// rules do (a trial runs out).
  WatchedTranscriptionAccess accessTo(TranscribedItem item);

  /// Where the transcript of [item] stands. An item whose transcript the
  /// host kept starts at [TranscriptionState.done].
  WatchedTranscriptionState stateOf(TranscribedItem item);

  /// Asks for the transcript of [item].
  ///
  /// Ignored while a request runs, and once it is done. Without access it
  /// ends at once in [TranscriptionAccess.refusal], and nothing is asked of
  /// the recogniser. Never throws: what goes wrong is the state.
  ///
  /// The recogniser tells the language from the sound; [language] names it
  /// instead. A transcript that is done is then heard again, unless it is in
  /// that language already. Its text is back when that is cancelled, and when
  /// that failed and the item is asked for with no language.
  void transcribe(TranscribedItem item, {TranscribedLanguage? language});

  /// Drops the running request of [item]: its state is
  /// [TranscriptionState.none] again, or the transcript it had before, and
  /// what was heard is gone. A recogniser that cannot stop runs on unheard.
  /// Does nothing when no request runs.
  void cancel(TranscribedItem item);
}
