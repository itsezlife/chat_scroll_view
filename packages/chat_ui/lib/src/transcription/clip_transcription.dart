import 'dart:async';

import 'package:chat_ui/src/transcription/clip_transcription_op.dart';
import 'package:chat_ui/src/transcription/spoken_words.dart';
import 'package:chat_ui/src/transcription/transcript_store.dart';
import 'package:chat_ui/src/transcription/transcription_route_policy.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:listen/listen.dart' as listen;
import 'package:mpx_core/mpx_core.dart';

/// The recording behind an item, as the host describes it.
@immutable
final class TranscribedRecording {
  /// A recording whose file [open] lends.
  const TranscribedRecording({
    required this.key,
    required this.mimeType,
    required this.open,
    required this.isSecret,
    this.duration,
    this.context = const SpeechContext(),
    this.mayBeKept = true,
  });

  /// What it is the recording of: a copy in another message has the same, and
  /// then the same transcript.
  final ContentKey key;

  /// What its file is, such as `audio/ogg` or `video/mp4`.
  final String mimeType;

  /// Lends the file, fetching it first where it is not here; throws when that
  /// fails. Called when its turn comes.
  final Future<ClipFile> Function() open;

  /// Whether it is of a secret chat. Then it does not leave the device, by any
  /// policy.
  final bool isSecret;

  /// How long it is, where that is known.
  final Duration? duration;

  /// Names that may be said in it.
  final SpeechContext context;

  /// Whether its transcript goes into the store. False for what is not to
  /// outlive its message, such as a recording heard once.
  final bool mayBeKept;
}

/// Finds the recording of an item; null when it is gone.
typedef TranscribedRecordingOf =
    TranscribedRecording? Function(TranscribedItem item);

/// The host's own rule for an item that would be heard at [place]: a plan, a
/// trial, a longest recording.
typedef TranscriptionAccessOf =
    TranscriptionAccess Function(TranscribedItem item, SpeechPlace place);

/// A [Transcription] over recognisers of finished recordings: one on the
/// [device], one on a [server], or both. [policy] says which of them hears a
/// recording.
///
/// - A recording is heard once however many items show it, and heard on when
///   the chat that asked is closed.
/// - What was written is kept in [store] with its language and its writer, and
///   is used whoever wrote it, also after [policy] changed.
/// - A recording no recogniser takes has no button, unless the user can do
///   something about it: then the tap ends in the reason.
/// - A failure is the item's state. Nothing is sent to a server after the
///   device failed.
///
/// The host closes the recognisers, after [dispose].
final class ClipTranscription implements Transcription {
  /// Transcribes what [recordingOf] finds. [accessOf] is the host's own rule,
  /// all items without one, and [accessChanges] tells when it changed.
  ClipTranscription({
    required this.recordingOf,
    required this.store,
    this.device,
    this.server,
    TranscriptionRoutePolicy policy = TranscriptionRoutePolicy.device,
    this.accessOf,
    this.accessChanges,
  }) : _$policy = policy {
    _changes.addListener(_readAccess);
  }

  /// The recogniser on the device. Give it also where it may be missing: it
  /// says so itself.
  final ClipRecogniser? device;

  /// The recogniser a recording is sent to.
  final ClipRecogniser? server;

  /// Finds the recording of an item.
  final TranscribedRecordingOf recordingOf;

  /// Keeps what was written.
  final TranscriptStore store;

  /// The host's rule, or null for none.
  final TranscriptionAccessOf? accessOf;

  /// Tells when [accessOf] may answer otherwise.
  final Listenable? accessChanges;

  final TranscriptionBoard _board = TranscriptionBoard();
  final Map<TranscribedItem, listen.ValueNotifier<TranscriptionAccess>>
  _$access = {};
  // The items whose kept transcript was looked for.
  final Set<TranscribedItem> _$sought = {};
  final Map<_JobKey, _Job> _$jobs = {};
  TranscriptionRoutePolicy _$policy;
  bool _$disposed = false;

  late final Listenable _changes = Listenable.merge([
    device?.refusals,
    server?.refusals,
    accessChanges,
  ]);

  late final Map<SpeechPlace, ClipRecogniser> _wired = {
    SpeechPlace.device: ?device,
    SpeechPlace.server: ?server,
  };

  /// Where a recording is heard. A change holds for what is heard from now on;
  /// a recording on a server that may not be there any more is taken back and
  /// heard where the new policy says.
  TranscriptionRoutePolicy get policy => _$policy;
  set policy(TranscriptionRoutePolicy policy) {
    if (_$disposed || policy == _$policy) return;
    _$policy = policy;
    _readAccess();
    for (final job in _$jobs.values.toList()) {
      if (job.place != SpeechPlace.server) continue;
      if (_routeOf(job.recording) ==
          const TranscriptionRoute.to(SpeechPlace.server)) {
        continue;
      }
      unawaited(job.events?.cancel());
      job
        ..events = null
        ..last = null;
      for (final run in job.runs.values.toList()) {
        run.wait();
      }
      if (_isLive(job)) _hear(job);
    }
  }

  @override
  listen.ValueListenable<TranscriptionAccess> accessTo(TranscribedItem item) =>
      _$access.putIfAbsent(
        item,
        () => listen.ValueNotifier(
          _accessTo(item) ??
              (_wired.isEmpty
                  ? TranscriptionAccess.hidden
                  : TranscriptionAccess.allowed),
        ),
      );

  @override
  listen.ValueListenable<TranscriptionState> stateOf(TranscribedItem item) {
    // Sought once, before anyone watches the state: a row reads it as it is
    // built, and may not be told of a change then.
    if (!_$disposed && _$sought.add(item)) _seek(item);
    return _board.stateOf(item);
  }

  void _seek(TranscribedItem item) {
    final recording = recordingOf(item);
    if (recording == null || !recording.mayBeKept) return;
    _whenRead(recording.key, (kept) {
      if (kept == null || _$disposed) return;
      if (_board.stateOf(item).value is TranscriptionState$None) {
        _board.restore(
          item,
          kept.text,
          words: kept.words,
          language: kept.language,
        );
      }
    });
  }

  @override
  void transcribe(TranscribedItem item, {TranscribedLanguage? language}) {
    if (_$disposed) return;
    final recording = recordingOf(item);
    final refusal = recording == null
        ? (_wired.isEmpty
              ? TranscriptionFailure.hidden
              : TranscriptionFailure.mediaMissing)
        : _accessOf(item, recording).refusal;
    if (recording == null || refusal != null) {
      _board.refuse(item, refusal!, asked: language);
      return;
    }
    final run = _board.start(item, language: language);
    if (run == null) return;
    final key = (recording.key, language, recording.isSecret);
    if (_$jobs[key] case final job?) {
      job.runs[item] = run;
      if (job.last case final last?) _tell(run, last, language);
      return;
    }
    final job = _$jobs[key] = _Job(key, recording, language);
    job.runs[item] = run;
    if (!recording.mayBeKept) return _hear(job);
    _whenRead(recording.key, (kept) {
      if (!_isLive(job)) return;
      // One asked for in a language is heard again, unless it is in that one.
      if (kept == null || (language != null && kept.language != language)) {
        return _hear(job);
      }
      _$jobs.remove(key);
      for (final run in job.runs.values.toList()) {
        run.hear(
          kept.text,
          isFinal: true,
          words: kept.words,
          language: kept.language,
        );
      }
    });
  }

  @override
  void cancel(TranscribedItem item) {
    if (!_board.cancel(item)) return;
    for (final job in _$jobs.values) {
      if (job.runs.remove(item) == null) continue;
      if (job.runs.isEmpty) _letGo(job);
      return;
    }
  }

  /// Stops every request. The recognisers and the store are the host's.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _changes.removeListener(_readAccess);
    _$jobs.values.toList().forEach(_letGo);
    _board.dispose();
    for (final access in _$access.values) {
      access.dispose();
    }
  }

  // Where it is heard is read here, as late as can be: the policy or the host's
  // rule may have changed while what is kept was read.
  void _hear(_Job job) {
    final SpeechPlace place;
    switch (_routeOf(job.recording)) {
      case TranscriptionRoute$Nowhere(:final reason):
        return _take(job, ClipHearing.failed(reason));
      case TranscriptionRoute$To(place: final to):
        place = to;
    }
    job.place = place;
    job.runs.removeWhere((item, run) {
      final refusal = accessOf?.call(item, place).refusal;
      if (refusal != null) run.fail(refusal);
      return refusal != null;
    });
    if (job.runs.isEmpty) return _letGo(job);
    final recording = job.recording;
    final events = _wired[place]!
        .hear(_clipOf(recording), language: SpokenWords.spoken(job.language))
        .listen(
          (hearing) => _take(job, hearing),
          onError: (Object error, StackTrace stackTrace) =>
              _take(job, ClipHearing.failed(SpeechFailure.failed(error))),
          // One that ends without a last word heard nothing to the end.
          onDone: () =>
              _take(job, const ClipHearing.failed(SpeechFailure.failed())),
        );
    if (_isLive(job)) {
      job.events = events;
    } else {
      unawaited(events.cancel());
    }
  }

  void _take(_Job job, ClipHearing hearing) {
    if (!_isLive(job)) return;
    job.last = hearing;
    switch (hearing) {
      case ClipHearing$Heard(:final speech):
        _$jobs.remove(job.key);
        _keep(
          job,
          KeptTranscript(
            speech.text.text,
            words: SpokenWords.wordsOf(speech.text),
            language: SpokenWords.languageOf(speech.language) ?? job.language,
            place: speech.writer.place,
            writer: speech.writer.name,
          ),
        );
      case ClipHearing$Failed(reason: SpeechFailure$NoSpeech()):
        _$jobs.remove(job.key);
        // Asked for in a language, it may only be the wrong one: what was kept
        // before stays.
        if (job.language == null) {
          _keep(job, KeptTranscript('', place: job.place));
        }
      case ClipHearing$Failed(:final reason):
        _$jobs.remove(job.key);
        ChatDiagnostics.current.emit(
          ChatEventLevel.warning,
          ChatEventCategory.media,
          ClipTranscriptionOp.notHeard,
          fields: () => {
            'place': ?job.place?.name,
            'reason': SpokenWords.failureOf(reason).reason.name,
          },
          error: switch (reason) {
            SpeechFailure$Failed(:final cause) => cause,
            _ => null,
          },
        );
      case ClipHearing$Waiting() ||
          ClipHearing$Downloading() ||
          ClipHearing$Hearing():
    }
    for (final run in job.runs.values.toList()) {
      _tell(run, hearing, job.language);
    }
  }

  static void _tell(
    TranscriptionRun run,
    ClipHearing hearing,
    TranscribedLanguage? asked,
  ) {
    switch (hearing) {
      case ClipHearing$Waiting():
        run.wait();
      case ClipHearing$Downloading(:final download, :final language):
        run.download(
          received: download.received,
          total: download.total,
          language: SpokenWords.languageOf(language),
        );
      case ClipHearing$Hearing(:final text) when text.isEmpty:
        run.wait();
      case ClipHearing$Hearing(:final text):
        run.hear(text.text, words: SpokenWords.wordsOf(text));
      case ClipHearing$Heard(speech: HeardClip(:final text, :final language)):
        run.hear(
          text.text,
          isFinal: true,
          words: SpokenWords.wordsOf(text),
          language: SpokenWords.languageOf(language) ?? asked,
        );
      case ClipHearing$Failed(reason: SpeechFailure$NoSpeech()):
        run.hear('', isFinal: true);
      case ClipHearing$Failed(:final reason):
        final failure = SpokenWords.failureOf(reason);
        run.fail(failure.reason, language: failure.language);
    }
  }

  void _keep(_Job job, KeptTranscript transcript) {
    if (!job.recording.mayBeKept) return;
    unawaited(
      Future.sync(() => store.keep(job.recording.key, transcript)).then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) =>
            _tellStore(ClipTranscriptionOp.notKept, error, stackTrace),
      ),
    );
  }

  // At once where the store has it in memory. A store that fails keeps nothing.
  void _whenRead(ContentKey key, void Function(KeptTranscript? kept) then) {
    final FutureOr<KeptTranscript?> read;
    try {
      read = store.read(key);
    } on Exception catch (error, stackTrace) {
      _tellStore(ClipTranscriptionOp.keptUnread, error, stackTrace);
      return then(null);
    }
    if (read is! Future<KeptTranscript?>) return then(read);
    unawaited(
      read
          .then<KeptTranscript?>(
            (kept) => kept,
            onError: (Object error, StackTrace stackTrace) {
              _tellStore(ClipTranscriptionOp.keptUnread, error, stackTrace);
              return null;
            },
          )
          .then(then),
    );
  }

  static void _tellStore(
    ClipTranscriptionOp op,
    Object error,
    StackTrace stackTrace,
  ) => ChatDiagnostics.current.emit(
    ChatEventLevel.warning,
    ChatEventCategory.media,
    op,
    error: error,
    stackTrace: stackTrace,
  );

  void _letGo(_Job job) {
    _$jobs.remove(job.key);
    unawaited(job.events?.cancel());
  }

  bool _isLive(_Job job) => identical(_$jobs[job.key], job);

  TranscriptionRoute _routeOf(TranscribedRecording recording) {
    final clip = _clipOf(recording);
    return _$policy.routeOf({
      for (final MapEntry(key: place, value: recogniser) in _wired.entries)
        place: () => recogniser.refusalOf(clip),
    }, isSecret: recording.isSecret);
  }

  static SpokenClip _clipOf(TranscribedRecording recording) => SpokenClip(
    key: recording.key,
    mimeType: recording.mimeType,
    open: recording.open,
    duration: recording.duration,
    context: recording.context,
  );

  TranscriptionAccess? _accessTo(TranscribedItem item) =>
      switch (recordingOf(item)) {
        final recording? => _accessOf(item, recording),
        null => null,
      };

  TranscriptionAccess _accessOf(
    TranscribedItem item,
    TranscribedRecording recording,
  ) => switch (_routeOf(recording)) {
    TranscriptionRoute$To(:final place) =>
      accessOf?.call(item, place) ?? TranscriptionAccess.allowed,
    TranscriptionRoute$Nowhere(:final reason) => switch (reason) {
      SpeechFailure$Unavailable() ||
      SpeechFailure$SoundNotSupported() => TranscriptionAccess.hidden,
      SpeechFailure$TooLong() => TranscriptionAccess.tooLong,
      // The user can do something about it, or is owed the reason.
      _ => TranscriptionAccess.allowed,
    },
  };

  // An item that is not found keeps the answer it had.
  void _readAccess() {
    for (final MapEntry(key: item, value: access)
        in _$access.entries.toList()) {
      if (_accessTo(item) case final now?) access.value = now;
    }
  }
}

/// What makes two requests one: the recording, the language it is asked for
/// in, and whether it may leave the device.
typedef _JobKey = (ContentKey, TranscribedLanguage?, bool isSecret);

/// One hearing and the items that wait for it.
final class _Job {
  _Job(this.key, this.recording, this.language);

  final _JobKey key;
  final TranscribedRecording recording;
  final TranscribedLanguage? language;
  final Map<TranscribedItem, TranscriptionRun> runs = {};
  SpeechPlace? place;
  StreamSubscription<ClipHearing>? events;
  ClipHearing? last;
}
