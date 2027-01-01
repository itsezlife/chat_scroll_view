import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_ui/src/listeners/controller_listeners.dart';
import 'package:chat_ui/src/record/chat_record_desk.dart';
import 'package:chat_ui/src/record/chat_record_focus_policy.dart';
import 'package:chat_ui/src/record/chat_record_policy.dart';
import 'package:chat_ui/src/record/chat_record_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show SendActionKind;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:mpx_core/mpx_core.dart';

/// What the user is asked before a recording is left.
enum ChatRecordQuestion {
  /// Whether to throw the recording away.
  discard,

  /// Whether to stop recording and keep the take for later.
  pause,

  /// Whether to go on recording after a cut: what was cut off is dropped.
  trim,
}

/// Whether [position], in the window's coordinates, is over a part of the
/// record control.
typedef ChatRecordRegion = bool Function(Offset position);

/// How the control is laid out, as far as its gesture needs to know.
@immutable
final class ChatRecordLayout {
  /// Creates a layout.
  const ChatRecordLayout({
    this.rowWidth = double.infinity,
    this.lockHeight = 0,
    this.width = RecordWidthClass.narrow,
  });

  /// How wide the row is that a recording slides over.
  final double rowWidth;

  /// How far up the lock is full, for a gesture that goes by place; 0 when
  /// there is no lock.
  final double lockHeight;

  /// How wide the window is.
  final RecordWidthClass width;

  @override
  bool operator ==(Object other) =>
      other is ChatRecordLayout &&
      other.rowWidth == rowWidth &&
      other.lockHeight == lockHeight &&
      other.width == width;

  @override
  int get hashCode => Object.hash(rowWidth, lockHeight, width);
}

/// The record control of one chat, with no widget: raw presses in, one
/// [ChatRecordState] out, over the app's one record session.
///
/// The host makes one per chat it opens, and only where it has a session; a
/// host with none makes no controller and offers no record action. The
/// session is the host's and is not disposed here.
///
/// ```dart
/// final record = ChatRecordController(
///   session: session,
///   desk: desk, // the one the session was made with
///   ownerKey: chatId,
///   policy: ChatRecordPolicy.of(platform),
///   confirm: askTheUser,
///   capabilities: capabilities,
///   feedback: feedback,
/// );
/// // The composer's action: onPointer: record.onPointer,
/// // wrap: a ChatRecordPressArea; its panel: record.value.panel.
/// ```
///
/// ## Before a recording
///
/// | The user may | Press | Tap | Hold |
/// | --- | --- | --- | --- |
/// | send this kind | — | the gesture's: switches the kind, or a hint | records |
/// | send only the other kind | — | switches to it | denied |
/// | send neither | denied | — | — |
/// | send no voice, but the session offers to dictate instead | — | the gesture's | dictates |
/// | send, but slow mode holds the start | — | the gesture's | denied |
/// | send, but the session records elsewhere | nothing | nothing | nothing |
///
/// "Denied" starts no session: the attempt goes to the capability feedback,
/// whose host shows it on the topmost surface. A tap keeps the kind when the
/// other one is denied. While slow mode holds the send, a recording that is
/// sent stops in its preview, and a preview stays there; both are denied.
///
/// ## Dictation
///
/// What the session offers of it (`RecordSession.dictationFor`) reaches the
/// gesture as it is: the host that gives its session a `RecordSpeech` has it,
/// by the session's `RecordSpeechPolicy`, and without one nothing changes. A
/// dictation has the panel of a recording and the same control; it is no
/// recording ([ChatRecordState.isRecording]), and its text goes to the host's
/// `RecordTextSink`.
///
/// ## Coming and going
///
/// Made, it brings back the take kept for the chat. [leave] and [letGo] end
/// the chat's hold on the recording by the platform's rule, [enter] takes it
/// up again, [dispose] leaves without asking. There is one controller on
/// screen per owner key.
///
/// ## Listeners
///
/// [addListener] hears [value] change; [addRequestListener] what only the
/// skin can do: a hint to show, the kinds to offer. A listener added twice
/// hears once. After [dispose] every call is a silent no-op.
final class ChatRecordController implements ValueListenable<ChatRecordState> {
  /// A control of [session] for the chat with [ownerKey].
  ///
  /// [desk] is the one the session asks. [kinds] are what the host offers
  /// here. [confirm] asks the user a question over the recording and
  /// completes with whether they agreed. [maySend] is the chat's own answer
  /// before a send: `wait` stops the recording while a price or a time is
  /// settled. [onActivity] hears what the user records, as often as the level
  /// changes, and null when they stopped: a throttle of the presence brings
  /// it to its cadence. [onRefused] hears why a recording did not start or go
  /// on, for the topmost surface. [onSpeechSettings] opens the host's settings
  /// of speech; without it they are not offered.
  ///
  /// [hintsShown] tells how often a hint was shown before and [onHintShown]
  /// hears the count to keep from now on: the host stores it, so that a hint
  /// shown a few times only stays learnt. Without them each controller counts
  /// for itself.
  ///
  /// [now] is the wall clock slow mode is read by, [clock] one that never
  /// goes back, for tests.
  ChatRecordController({
    required RecordSession session,
    required ChatRecordDesk desk,
    required this.ownerKey,
    required this.policy,
    required Future<bool> Function(ChatRecordQuestion question) confirm,
    Set<RecordKind> kinds = const {RecordKind.voice, RecordKind.round},
    ChatCapabilitiesSource? capabilities,
    CapabilityFeedback feedback = CapabilityFeedback.none,
    ChatRecordSendRule? maySend,
    ValueChanged<SendActionKind?>? onActivity,
    ValueChanged<RecordRefusal>? onRefused,
    this.onSpeechSettings,
    int Function(RecordHint hint)? hintsShown,
    void Function(RecordHint hint, int times)? onHintShown,
    DateTime Function()? now,
    ValueGetter<Duration>? clock,
  }) : assert(kinds.isNotEmpty, 'a record control needs a kind to record'),
       kinds = Set.unmodifiable(kinds),
       _session = session,
       _desk = desk,
       _confirm = confirm,
       _capabilities = capabilities,
       _feedback = feedback,
       _hostMaySend = maySend,
       _onActivity = onActivity,
       _onRefused = onRefused,
       _hintsShown = hintsShown,
       _onHintShown = onHintShown,
       _now = now ?? DateTime.now,
       _clock = clock ?? _elapsed {
    _$lastOwner = session.phase.value.ownerKey;
    session.phase.addListener(_onPhase);
    _$cues = session.cues.listen(_onCue);
    capabilities?.addListener(_refresh);
    session.dictationChanges?.addListener(_refresh);
    enter();
  }

  /// Whose recordings these are: the chat's key.
  final Object ownerKey;

  /// The platform's rules.
  final ChatRecordPolicy policy;

  /// What may be recorded here.
  final Set<RecordKind> kinds;

  /// Opens the settings of speech; null where the host has none.
  final VoidCallback? onSpeechSettings;

  /// How the control is laid out; the skin sets it.
  ChatRecordLayout layout = const ChatRecordLayout();

  /// Whether the control is laid out from right to left, so that it cancels
  /// to the right; the press area sets it.
  bool isMirrored = false;

  final RecordSession _session;
  final ChatRecordDesk _desk;
  final Future<bool> Function(ChatRecordQuestion question) _confirm;
  final ChatCapabilitiesSource? _capabilities;
  final CapabilityFeedback _feedback;
  final ChatRecordSendRule? _hostMaySend;
  final ValueChanged<SendActionKind?>? _onActivity;
  final ValueChanged<RecordRefusal>? _onRefused;
  final int Function(RecordHint hint)? _hintsShown;
  final void Function(RecordHint hint, int times)? _onHintShown;
  final DateTime Function() _now;
  final ValueGetter<Duration> _clock;

  static final Stopwatch _$stopwatch = Stopwatch()..start();
  static Duration _elapsed() => _$stopwatch.elapsed;

  final ControllerValue<ChatRecordState> _$state = ControllerValue(
    const ChatRecordState(),
  );
  final ControllerListeners<ValueChanged<RecordIntent>> _$requestListeners =
      ControllerListeners();
  late final StreamSubscription<RecordCue> _$cues;
  bool _$disposed = false;

  /// Takes the chat's answers off the desk; null while the chat is left.
  void Function()? _$close;

  /// Whether the kept take is still to be asked for: the session was busy.
  bool _$restores = false;

  /// Whose recording a cue of an idle session is about.
  Object? _$lastOwner;

  /// Whether the switch of the kind under way was asked for here.
  bool _$switching = false;

  /// Whether the chat was told that the user records.
  bool _$isActive = false;

  /// Whether a recording that only starts was locked already.
  bool _$locksAtStart = false;

  /// Whether the recording under way is told to end here with a take.
  bool _$ends = false;

  /// Whether the press that ends it tells its own hint.
  bool _$hints = false;

  /// Whether the last one was too short for that.
  bool _$wasTooShort = false;

  /// How the last one ended.
  ChatRecordEnding? _$ending;

  /// Whether a question is open.
  bool _$asking = false;

  /// Whether the take the recording under way becomes is sent as its words.
  bool _$sendsWords = false;

  /// The settings of speech, on their way to be opened, and when they were
  /// asked for.
  Timer? _$settings;
  Duration? _settingsAt;

  // --- State -----------------------------------------------------------------

  @override
  ChatRecordState get value => _$state.value;

  /// What a recording does with the text field now, by the last press and the
  /// width of the window.
  ChatRecordFocusRules get focusRules =>
      policy.focus.rulesFor(_input, layout.width);

  /// Whether the chat has its hold on the recording: made or entered, and not
  /// left since.
  bool get isEntered => _$close != null;

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  /// Whether the recording or the take there is was begun by the phone raised
  /// to the ear. A take brought back after the chat was left counts as one
  /// begun by hand.
  bool get isRaised => _$raised;
  bool _$raised = false;

  /// Whether a voice message may be recorded here: it is offered and the chat
  /// allows it. A slow mode that holds the send is no matter.
  bool get mayRecordVoice =>
      !_$disposed &&
      kinds.contains(RecordKind.voice) &&
      _rightDenial(RecordKind.voice) == null;

  @override
  void addListener(VoidCallback listener) => _$state.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _$state.removeListener(listener);

  /// Hears the intents that are the control's to carry out
  /// (`RecordIntent.isForControl`): the hint to show, the kinds to offer.
  void addRequestListener(ValueChanged<RecordIntent> listener) =>
      _$requestListeners.add(listener);

  /// The session's answers for a skin: which hints there are and how often.
  RecordSkinPolicy get skinPolicy => _session.skin;

  /// Stops [listener] hearing them.
  void removeRequestListener(ValueChanged<RecordIntent> listener) =>
      _$requestListeners.remove(listener);

  final Map<RecordHint, int> _hintCounts = {};

  int _shownBefore(RecordHint hint) =>
      _hintsShown?.call(hint) ?? _hintCounts[hint] ?? 0;

  /// Whether [hint] is to be shown once more on this platform.
  bool isHintDue(RecordHint hint) =>
      !_$disposed && skinPolicy.shows(hint, shown: _shownBefore(hint));

  /// Counts [hint] as shown when it is due, and answers whether it was: the
  /// one who shows it asks here as it appears.
  bool takeHint(RecordHint hint) {
    if (!isHintDue(hint)) return false;
    _countHint(hint, _shownBefore(hint) + 1);
    return true;
  }

  /// The user did what [hint] tells: it is not shown again.
  void _learnHint(RecordHint hint) {
    final most = skinPolicy.hints[hint];
    if (most != null && isHintDue(hint)) _countHint(hint, most);
  }

  void _countHint(RecordHint hint, int times) {
    _hintCounts[hint] = times;
    _onHintShown?.call(hint, times);
  }

  bool get _isMine => _session.phase.value.ownerKey == ownerKey;

  void _refresh() {
    if (_$disposed) return;
    final session = _session.phase.value;
    final isElsewhere =
        session.ownerKey != null && session.ownerKey != ownerKey;
    final phase = _isMine
        ? session
        : RecordPhase.idle(
            kind: kinds.contains(session.kind) ? session.kind : kinds.first,
          );
    final other = _otherThan(phase.kind);
    _$state.value = ChatRecordState(
      phase: phase,
      progress: _gesture.progress,
      isPressed: _gesture.isPressed,
      panel: switch (phase) {
        RecordPhase$RecordingHeld() ||
        RecordPhase$RecordingLocked() ||
        RecordPhase$Paused() ||
        RecordPhase$DictatingHeld() ||
        RecordPhase$DictatingLocked() ||
        RecordPhase$DictationPaused() => ChatRecordPanel.recording,
        RecordPhase$Preview() => ChatRecordPanel.preview,
        RecordPhase$Finishing() => value.panel,
        RecordPhase$Idle() ||
        RecordPhase$Starting() ||
        RecordPhase$Refused() => ChatRecordPanel.none,
      },
      canSwitchKind: other != null && _buttonDenial(other) == null,
      denial: _buttonDenial(phase.kind),
      dictation: phase.kind == RecordKind.voice
          ? _session.dictationFor(ownerKey)
          : RecordDictationOffer.none,
      isElsewhere: isElsewhere,
      isLocked: switch (phase) {
        RecordPhase$Starting() => _$locksAtStart,
        RecordPhase$RecordingLocked() ||
        RecordPhase$Paused() ||
        RecordPhase$DictatingLocked() ||
        RecordPhase$DictationPaused() => true,
        RecordPhase() => false,
      },
      wasTooShort: _$wasTooShort,
      ending: _$ending,
      showsStart: switch (phase) {
        RecordPhase$Starting(:final step) =>
          policy.showsBeforeAccess || step == RecordStartStep.opening,
        RecordPhase() => false,
      },
    );
  }

  RecordKind? _otherThan(RecordKind kind) =>
      kinds.where((other) => other != kind).firstOrNull;

  // --- The session -----------------------------------------------------------

  void _onPhase() {
    final phase = _session.phase.value;
    if (phase.ownerKey case final owner?) _$lastOwner = owner;
    switch (phase) {
      case RecordPhase$Refused(:final reason):
        // What it was before follows in the same turn: there is nothing to
        // show.
        if (_isMine) _onRefused?.call(reason);
        return;
      case RecordPhase$Starting():
        _$ending = null;
      case RecordPhase$Idle():
        _$locksAtStart = false;
        _$raised = false;
      case RecordPhase():
        _$locksAtStart = false;
        _$ending = null;
    }
    _followWords(phase);
    final isIdle = phase is RecordPhase$Idle;
    // One long enough finishes or waits before the session is idle again.
    final wasTooShort = isIdle && _$ends;
    final recorded = _recordedOf(value.phase);
    // The system's question took the press: it was held long enough.
    final wasAsked = switch (value.phase) {
      RecordPhase$Starting(:final step) => step == RecordStartStep.asking,
      RecordPhase() => false,
    };
    _$wasTooShort = wasTooShort || isIdle && _$wasTooShort;
    _refresh();
    _tellActivity();
    if (wasTooShort && !wasAsked && !_$hints) {
      if (policy.hintsUnder case final under? when recorded < under) {
        _request(const RecordIntent.showHint(RecordHint.hold));
      }
    }
    if (isIdle && _$restores) {
      // After whatever the session is in the middle of.
      scheduleMicrotask(_restore);
    }
  }

  static Duration _recordedOf(RecordPhase phase) => switch (phase) {
    RecordPhase$RecordingHeld(:final recording) ||
    RecordPhase$RecordingLocked(:final recording) ||
    RecordPhase$Paused(:final recording) => recording.elapsed,
    RecordPhase() => Duration.zero,
  };

  void _tellActivity() {
    if (!policy.sendsActivity) return;
    if (value.isRecording) {
      _$isActive = true;
      _onActivity?.call(switch (value.kind) {
        RecordKind.voice => SendActionKind.recordingVoice,
        RecordKind.round => SendActionKind.recordingRound,
      });
    } else if (_$isActive) {
      _$isActive = false;
      _onActivity?.call(null);
    }
  }

  void _onCue(RecordCue cue) {
    final bool isMine;
    if (cue == RecordCue.kindSwitched) {
      isMine = _$switching;
      _$switching = false;
    } else {
      isMine = _$lastOwner == ownerKey;
    }
    if (!isMine) return;
    if (_endingOf(cue) case final ending?) {
      _$ending = ending;
      // A refusal is still told: what it was before follows, and tells this.
      if (_session.phase.value is RecordPhase$Idle) _refresh();
    }
    if (policy.moments[cue] case final moment?) ChromeCues.play(moment);
  }

  static ChatRecordEnding? _endingOf(RecordCue cue) => switch (cue) {
    RecordCue.sent => ChatRecordEnding.sent,
    RecordCue.cancelled => ChatRecordEnding.cancelled,
    RecordCue.previewDeleted => ChatRecordEnding.previewDeleted,
    RecordCue.tooShort => ChatRecordEnding.tooShort,
    RecordCue.refused => ChatRecordEnding.refused,
    RecordCue.started ||
    RecordCue.raised ||
    RecordCue.locked ||
    RecordCue.paused ||
    RecordCue.resumed ||
    RecordCue.stopped ||
    RecordCue.kindSwitched => null,
  };

  // --- Coming and going ------------------------------------------------------

  /// The chat is on screen: the take kept for it comes back into its preview,
  /// as soon as the session is free.
  void enter() {
    if (_$disposed || isEntered) return;
    _$close = _desk.open(ownerKey, _maySend);
    _$restores = !_isMine;
    _refresh();
    _restore();
  }

  void _restore() {
    if (!_$restores || !isEntered) return;
    if (_session.phase.value is! RecordPhase$Idle) return;
    _$restores = false;
    unawaited(_session.restore(ownerKey));
  }

  /// The chat is about to leave the screen. By the platform's rule its
  /// recording is kept as a take, or the answer says what to ask and nothing
  /// changes. Without [mayAsk] it leaves whatever the answer.
  RecordLeave leave({bool mayAsk = true}) {
    if (_$disposed || !isEntered) return RecordLeave.mayLeave;
    final isFinishing =
        _isMine && _session.phase.value is RecordPhase$Finishing;
    final answer = _session.leave(ownerKey, mayAsk: mayAsk);
    if (answer != RecordLeave.mayLeave) return answer;
    _$close?.call();
    _$close = null;
    _$restores = false;
    _endPress();
    _refresh();
    if (isFinishing) _followFinishing(_session, _desk, ownerKey);
    return answer;
  }

  /// Whether the chat lets go of its recording: before the chat is left,
  /// before a player bar is closed and before a jump that leads away from it.
  ///
  /// It asks what the platform asks. True, and the recording is kept or
  /// thrown away; false vetoes, and nothing changed. False too while a
  /// question is open. A chat that stays on screen after all calls [enter].
  Future<bool> letGo() async {
    if (_$disposed || !isEntered) return true;
    if (_$asking) return false;
    switch (leave()) {
      case RecordLeave.mayLeave:
        return true;
      case RecordLeave.asksToDiscard:
        if (!await _ask(ChatRecordQuestion.discard)) return false;
        _applyToMine(const RecordIntent.cancel());
      case RecordLeave.asksToPause:
        if (!await _ask(ChatRecordQuestion.pause)) return false;
    }
    leave(mayAsk: false);
    return true;
  }

  /// Leaves without asking and stops telling anyone.
  void dispose() {
    if (_$disposed) return;
    leave(mayAsk: false);
    _$disposed = true;
    _$settings?.cancel();
    _endPress();
    _session.phase.removeListener(_onPhase);
    unawaited(_$cues.cancel());
    _capabilities?.removeListener(_refresh);
    _session.dictationChanges?.removeListener(_refresh);
    _$requestListeners.close();
    _regions.clear();
    _inside.clear();
    _$state.dispose();
  }

  /// A send that was under way as the chat left may come back untaken, into a
  /// preview nobody shows, and hold the session: it is left once more.
  static void _followFinishing(
    RecordSession session,
    ChatRecordDesk desk,
    Object ownerKey,
  ) {
    late final VoidCallback follow;
    follow = () {
      if (session.phase.value is RecordPhase$Finishing) return;
      session.phase.removeListener(follow);
      if (desk.isOpen(ownerKey)) return;
      session.leave(ownerKey, mayAsk: false);
    };
    session.phase.addListener(follow);
  }

  Future<bool> _ask(ChatRecordQuestion question) async {
    if (_$asking) return false;
    _$asking = true;
    try {
      return await _confirm(question) && !_$disposed;
    } finally {
      _$asking = false;
    }
  }

  // --- Rights ----------------------------------------------------------------

  static CapabilityAction _actionOf(RecordKind kind) => switch (kind) {
    RecordKind.voice => CapabilityAction.sendVoice,
    RecordKind.round => CapabilityAction.sendRoundVideo,
  };

  DenialReason? _rightDenial(RecordKind kind) =>
      _capabilities?.value.sending.reasonFor(_actionOf(kind));

  /// Why the button gives nothing for [kind]: a voice that may not be sent is
  /// no reason where the button dictates in its place.
  DenialReason? _buttonDenial(RecordKind kind) => switch (kind) {
    RecordKind.voice
        when _session.dictationFor(ownerKey) == RecordDictationOffer.hold =>
      null,
    _ => _rightDenial(kind),
  };

  /// Reports why [kind] may not be sent, or, where slow mode [counts], why
  /// not now. False when it may.
  bool _denies(RecordKind kind, {required bool counts}) {
    if (_rightDenial(kind) case final reason?) {
      _report(_actionOf(kind), reason);
      return true;
    }
    final slowMode = _capabilities?.value.slowMode ?? SlowMode.none;
    final now = _now();
    if (!counts || slowMode.canSendAt(now)) return false;
    final remaining = slowMode.remainingAt(now);
    _report(
      CapabilityAction.sendNow,
      remaining > Duration.zero
          ? DenialReason.restricted(until: now.add(remaining))
          : const DenialReason.sendPending(),
      remaining: remaining > Duration.zero ? remaining : null,
    );
    return true;
  }

  final Map<CapabilityAction, Duration> _reportedAt = {};

  void _report(
    CapabilityAction action,
    DenialReason reason, {
    Duration? remaining,
  }) {
    final at = _clock();
    final last = _reportedAt[action];
    final repeated = last != null && at - last < policy.deniedRepeatWindow;
    if (!repeated) _reportedAt[action] = at;
    _feedback.onDenied(
      action,
      reason,
      consumer: CapabilityConsumer.composer,
      remaining: remaining,
      repeated: repeated,
    );
  }

  /// Reports a start that is denied, with the moment of a refused press.
  bool _deniesStart(RecordKind kind) {
    final holdsStart = policy.slowMode == ChatRecordSlowMode.holdsStart;
    if (!_denies(kind, counts: holdsStart)) return false;
    ChromeCues.play(ChromeMoment.recordRefused);
    return true;
  }

  RecordSendAnswer _maySend(RecordKind kind) {
    if (_denies(kind, counts: true)) {
      return _session.phase.value is RecordPhase$Preview
          ? const RecordSendAnswer.no()
          // Stops into the preview, where it can wait.
          : RecordSendAnswer.wait(Future.value(false));
    }
    return _hostMaySend?.call(kind) ?? const RecordSendAnswer.send();
  }

  // --- The press -------------------------------------------------------------

  RecordGestureState _gesture = RecordGestureState.none;
  RecordInputClass _input = RecordInputClass.touch;
  Timer? _wake;
  final Set<ChatRecordRegion> _regions = {};
  final Set<ChatRecordRegion> _inside = {};

  /// The one pointer followed, where it went down and how fast it goes.
  ({int id, Offset origin, VelocityTracker velocity})? _pointer;

  /// When a press of the button sent; null once it does not matter.
  Duration? _sentAt;

  /// Adds a part of the control: letting go over none of them is outside.
  /// Without any, everywhere is inside.
  void addRegion(ChatRecordRegion region) => _regions.add(region);

  /// Takes a part of the control away.
  void removeRegion(ChatRecordRegion region) => _regions.remove(region);

  /// Adds a part of the page a press on which is no press outside, though the
  /// button is not let go over it: the composer, the picture of a round
  /// video.
  void addInside(ChatRecordRegion region) => _inside.add(region);

  /// Takes that part away.
  void removeInside(ChatRecordRegion region) => _inside.remove(region);

  /// Whether a press at [position] would be one beside the recording that
  /// [pressOutside] asks about: such a press belongs to nothing under it.
  ///
  /// By [ChatRecordPolicy.asksOnPressOutside], while a recording goes on by
  /// itself or a take waits. One that is still held is ended by the finger
  /// that holds it. Without any part of the control known nothing is outside.
  bool isPressOutside(Offset position) =>
      !_$disposed &&
      isEntered &&
      policy.asksOnPressOutside &&
      switch (value.phase) {
        RecordPhase$RecordingLocked() ||
        RecordPhase$Paused() ||
        RecordPhase$Preview() ||
        RecordPhase$DictatingLocked() ||
        RecordPhase$DictationPaused() => true,
        RecordPhase$Idle() ||
        RecordPhase$Starting() ||
        RecordPhase$RecordingHeld() ||
        RecordPhase$Finishing() ||
        RecordPhase$Refused() ||
        RecordPhase$DictatingHeld() => false,
      } &&
      !_isInside(position) &&
      !_inside.any((region) => region(position));

  /// The chat was pressed beside its recording: asks whether to throw it
  /// away, once however often it is pressed.
  void pressOutside() {
    if (_$disposed) return;
    unawaited(_askToDiscard());
  }

  /// Takes the raw events of the composer's action: one down, its moves, one
  /// up or cancel. Other pointers meanwhile are left out.
  void onPointer(PointerEvent event) {
    if (_$disposed) return;
    if (event is PointerDownEvent) return _down(event);
    final pointer = _pointer;
    if (pointer == null || event.pointer != pointer.id) return;
    final way = event.position - pointer.origin;
    switch (event) {
      case PointerMoveEvent():
        pointer.velocity.addPosition(event.timeStamp, event.position);
        _step(
          RecordGestureEvent.moved(
            at: _clock(),
            dx: _along(way.dx),
            dy: way.dy,
            isInside: _isInside(event.position),
          ),
        );
      case PointerUpEvent():
        _pointer = null;
        final speed = pointer.velocity.getVelocity().pixelsPerSecond;
        _step(
          RecordGestureEvent.up(
            at: _clock(),
            dx: _along(way.dx),
            dy: way.dy,
            vx: _along(speed.dx),
            vy: speed.dy,
            isInside: _isInside(event.position),
          ),
        );
      case PointerCancelEvent():
        _pointer = null;
        _step(RecordGestureEvent.cancelled(at: _clock()));
    }
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null || !_takesPress()) return;
    _pointer = (
      id: event.pointer,
      origin: event.position,
      velocity: VelocityTracker.withKind(event.kind)
        ..addPosition(event.timeStamp, event.position),
    );
    _input = switch (event.kind) {
      PointerDeviceKind.mouse ||
      PointerDeviceKind.trackpad => RecordInputClass.mouse,
      _ => RecordInputClass.touch,
    };
    _step(
      RecordGestureEvent.down(
        at: _clock(),
        input: _input,
        isSecondary: event.buttons & kSecondaryButton != 0,
      ),
    );
  }

  /// Whether a press of the button means anything now; a denied one is told.
  bool _takesPress() {
    if (value.isElsewhere) return false;
    if (value.phase is! RecordPhase$Idle) return true;
    if (_sentAt case final sentAt?) {
      if (_clock() - sentAt < policy.sendGuard) return false;
      _sentAt = null;
    }
    return !(value.isForbidden && _deniesStart(value.kind));
  }

  double _along(double dx) => isMirrored ? -dx : dx;

  bool _isInside(Offset position) =>
      _regions.isEmpty || _regions.any((region) => region(position));

  /// Forgets a press whose recording is gone.
  void _endPress() {
    _wake?.cancel();
    _wake = null;
    _pointer = null;
    _gesture = RecordGestureState.none;
  }

  /// The button was activated without a pointer, by assistive technology or
  /// the keyboard: starts a recording that goes on by itself, or sends it.
  void activate() {
    if (_$disposed || !_takesPress()) return;
    switch (value.phase) {
      case RecordPhase$Idle():
        _carryOut([
          if (value.dictation == RecordDictationOffer.hold)
            const RecordIntent.dictate()
          else
            const RecordIntent.start(),
          const RecordIntent.lock(),
        ]);
      case RecordPhase$RecordingLocked() ||
          RecordPhase$Paused() ||
          RecordPhase$Preview():
        _carryOut(const [RecordIntent.send()]);
      case RecordPhase$DictatingLocked() || RecordPhase$DictationPaused():
        _carryOut(const [RecordIntent.sendText()]);
      case RecordPhase$Starting() ||
          RecordPhase$RecordingHeld() ||
          RecordPhase$DictatingHeld() ||
          RecordPhase$Finishing() ||
          RecordPhase$Refused():
        break;
    }
  }

  // --- The words -------------------------------------------------------------

  /// The words were chosen in place of the voice: they go to the host's
  /// `RecordTextSink`, and the take is over once they are taken.
  ///
  /// A take that waits is sent so at once. A recording under way is stopped
  /// first, where `RecordLiveTextPolicy.sendsWhileListening` allows it; what
  /// does not go stays, a take in its preview. Without words nothing happens,
  /// and a burst of taps sends once.
  void sendText() {
    if (!_ownsSession || _$asking || _$sendsWords) return;
    switch (_session.phase.value) {
      case RecordPhase$Preview(:final take)
          when !(take.keptTranscript?.isEmpty ?? true):
        _carryOut(const [RecordIntent.sendText()]);
      case RecordPhase$RecordingLocked(
            recording: LiveRecording(:final transcript?),
          )
          when policy.liveText.sendsWhileListening && !transcript.isEmpty:
        _$sendsWords = true;
        _carryOut(const [RecordIntent.stopToPreview()]);
      case RecordPhase():
        break;
    }
  }

  /// A recording whose words were sent became a take, or did not.
  void _followWords(RecordPhase phase) {
    if (!_$sendsWords) return;
    switch (phase) {
      case RecordPhase$RecordingLocked() || RecordPhase$Paused() when _isMine:
        // It still stops.
        break;
      case RecordPhase$Preview() when _isMine:
        _$sendsWords = false;
        // After whatever the session is in the middle of.
        scheduleMicrotask(sendText);
      case RecordPhase():
        _$sendsWords = false;
    }
  }

  /// What is said is in [language], null to tell it from the sound. What was
  /// written since the sound began is written anew, and a model that is
  /// missing is fetched. Without a text that is being written nothing happens,
  /// nor for a second tap on the same one.
  void pickLanguage(SpokenLanguage? language) {
    if (!_ownsSession) return;
    final speech = switch (_session.phase.value) {
      RecordPhase$RecordingLocked(:final recording) ||
      RecordPhase$Paused(:final recording) => recording.speech,
      RecordPhase$DictatingHeld(:final dictation) ||
      RecordPhase$DictatingLocked(:final dictation) ||
      RecordPhase$DictationPaused(:final dictation) => dictation.speech,
      RecordPhase$Preview(:final speech) ||
      RecordPhase$Finishing(:final speech) => speech,
      RecordPhase() => null,
    };
    if (speech == null || speech.stage.isOver) return;
    final isPicked =
        speech.isLanguagePicked == (language != null) &&
        (language == null || speech.language == language);
    // The one whose model waits is picked again to ask for it.
    final asksForModel = switch (speech.stage) {
      LiveSpeechStage$NeedsModel(language: final missing) =>
        missing == language,
      LiveSpeechStage() => false,
    };
    if (isPicked && !asksForModel) return;
    _session.pickLanguage(language);
  }

  /// Goes on with the text that ends without waiting for its last words.
  void skipLastWords() {
    if (_waitsForWords) _carryOut(const [RecordIntent.skipLastWords()]);
  }

  /// Takes the text that waits for its last words back: a take is in its
  /// preview again, a dictation is gone.
  void takeTextBack() {
    if (_waitsForWords) _carryOut(const [RecordIntent.cancel()]);
  }

  bool get _waitsForWords =>
      _ownsSession &&
      switch (_session.phase.value) {
        RecordPhase$Finishing(:final speech) => speech != null,
        RecordPhase() => false,
      };

  /// Opens the settings of speech ([onSpeechSettings]), once however often it
  /// is tapped. What is recorded is paused first, and they open
  /// `RecordLiveTextPolicy.settingsAfter` later.
  void openSpeechSettings() {
    final open = onSpeechSettings;
    if (_$disposed || open == null) return;
    final now = _clock();
    final guard = policy.liveText.settingsAfter + policy.sendGuard;
    if (_settingsAt case final last? when now - last < guard) return;
    _settingsAt = now;
    final pauses = switch (_session.phase.value) {
      RecordPhase$RecordingLocked() || RecordPhase$DictatingLocked() => _isMine,
      RecordPhase() => false,
    };
    if (pauses) tap(RecordButton.pause);
    _$settings = Timer(
      pauses ? policy.liveText.settingsAfter : Duration.zero,
      open,
    );
  }

  /// Another button of the control was tapped: cancel, or pause, which goes
  /// on from the preview.
  void tap(RecordButton button) =>
      _step(RecordGestureEvent.tapped(button, at: _clock()));

  /// A key went down that the host gave [key]'s meaning. Whether it did
  /// anything: one that did not is another's. While a question is open no key
  /// does.
  bool key(RecordKey key, {bool isRepeat = false}) {
    if (_$disposed || _$asking || value.isElsewhere) return false;
    final kind = switch (key) {
      RecordKey.recordVoice => RecordKind.voice,
      RecordKey.recordRound => RecordKind.round,
      RecordKey.submit || RecordKey.togglePreview || RecordKey.dismiss => null,
    };
    if (kind != null &&
        kind != value.kind &&
        kinds.contains(kind) &&
        policy.gesture.keys.contains(key) &&
        !isRepeat &&
        value.phase is RecordPhase$Idle &&
        _buttonDenial(kind) != null) {
      // The gesture sees no other kind to switch to, and would say nothing.
      return _deniesStart(kind);
    }
    return _step(RecordGestureEvent.key(key, at: _clock(), isRepeat: isRepeat));
  }

  /// Hears [event] and carries out what it means; whether it meant anything.
  bool _step(RecordGestureEvent event) {
    if (_$disposed) return false;
    final before = _gesture;
    final (:state, :intents) = policy.gesture.step(
      before,
      event,
      RecordGestureContext(
        phase: value.phase,
        canSwitchKind: value.canSwitchKind,
        dictation: _session.dictationFor(ownerKey),
        rowWidth: layout.rowWidth,
        lockHeight: layout.lockHeight,
        width: layout.width,
      ),
    );
    _gesture = state;
    _wake?.cancel();
    _wake = switch (state.wakesAt) {
      final at? => Timer(at - _clock(), () {
        // A timer may be a little ahead of the clock: it is time all the same.
        final now = _clock();
        _step(RecordGestureEvent.time(at: now < at ? at : now));
      }),
      null => null,
    };
    _armCancel(before, state);
    _refresh();
    _carryOut(intents);
    return intents.isNotEmpty;
  }

  /// Tells the moment a held recording is slid to where letting go cancels.
  void _armCancel(RecordGestureState before, RecordGestureState after) {
    final isHeld = switch (value.phase) {
      RecordPhase$RecordingHeld() || RecordPhase$DictatingHeld() => true,
      _ => false,
    };
    if (!after.isPressed || !isHeld) return;
    final at = switch (policy.gesture.rulesFor(_input, layout.width)) {
      RecordPressRules$Hold(
        slide: RecordSlideRules$ByDistance(:final releaseCancels),
      ) =>
        releaseCancels,
      RecordPressRules$Hold() => 1.0,
      RecordPressRules$Click() => null,
    };
    if (at == null) return;
    if (before.progress.cancel < at && after.progress.cancel >= at) {
      ChromeCues.play(ChromeMoment.recordCancelArmed);
    }
  }

  // --- Intents ---------------------------------------------------------------

  /// Makes [kind] the next recording's, as when it was chosen from a menu.
  void switchKind(RecordKind kind) {
    if (_$disposed || !kinds.contains(kind) || value.kind == kind) return;
    if (_session.phase.value is! RecordPhase$Idle) return;
    _$switching = true;
    _session.switchKind(ownerKey, kind);
  }

  /// Keeps only [range] of the take in the preview; null keeps all of it.
  /// Not [settled] while a finger still moves an end.
  void trim(RecordTrim? range, {bool settled = true}) {
    if (_ownsSession) _session.trim(range, settled: settled);
  }

  /// Plays the take in the preview, from where it stands.
  void playPreview() {
    if (_ownsSession) _session.playPreview();
  }

  /// Holds it.
  void pausePreview() {
    if (_ownsSession) _session.pausePreview();
  }

  /// Plays the take in the preview, or holds it.
  void togglePreview() => _applyToMine(const RecordIntent.togglePreview());

  /// Moves the take in the preview to [position]. Not [settled] while a
  /// finger still moves it.
  void seekPreview(Duration position, {bool settled = true}) {
    if (_ownsSession) _session.seekPreview(position, settled: settled);
  }

  /// How long a recording of [kind] may be; null for any length.
  Duration? longestOf(RecordKind kind) => _session.longestOf(kind);

  /// Changes a round video that records to the other camera, where its
  /// `LiveRecording.camera` says that it can. One that only starts takes no
  /// change, and keeps none for later.
  void switchCamera() {
    if (_ownsSession) _session.switchCamera();
  }

  /// Turns the light of a round video that records on or off, where its camera
  /// has one. One that only starts takes no change, and keeps none for later.
  void setFlash({required bool on}) {
    if (_ownsSession) _session.setFlash(on: on);
  }

  /// Two fingers on a round video that records are [scale] times as far apart
  /// as they came down: its camera comes nearer, where it does that. One that
  /// only starts takes no change.
  void zoom(double scale) {
    if (_ownsSession) _session.zoom(scale);
  }

  /// The fingers of [zoom] let go: the camera goes back.
  void endZoom() {
    if (_ownsSession) _session.endZoom();
  }

  /// Lets the recording be opened only once, or freely.
  void setViewOnce({required bool viewOnce}) {
    if (_ownsSession) _session.setViewOnce(viewOnce: viewOnce);
  }

  /// Starts a recording with no press on the button, [raised] when the phone
  /// at the ear did: that is a voice message whatever the button shows. False
  /// when it is denied, not offered or the session is busy.
  bool start({bool raised = false}) {
    if (_$disposed) return false;
    if (raised && !kinds.contains(RecordKind.voice)) return false;
    final kind = raised ? RecordKind.voice : value.kind;
    if (_session.phase.value is! RecordPhase$Idle || _deniesStart(kind)) {
      return false;
    }
    // The session may stand on a kind that is not offered here.
    if (_session.phase.value.kind != kind) _session.switchKind(ownerKey, kind);
    _$raised = raised;
    return _session.start(ownerKey, raised: raised);
  }

  /// Goes on with a take a raise began, the phone being at the ear again.
  /// False when there is none.
  bool resumeRaised() {
    if (!_ownsSession || !_$raised) return false;
    if (_session.phase.value is! RecordPhase$Preview) return false;
    unawaited(_resume());
    return true;
  }

  /// The phone left the ear: a recording a raise began waits in its preview,
  /// and one that only starts is off. One begun by hand goes on.
  void lowered() {
    if (!_ownsSession || !_$raised) return;
    switch (_session.phase.value) {
      case RecordPhase$Starting():
        _applyToMine(const RecordIntent.cancel());
      case RecordPhase$RecordingHeld() || RecordPhase$RecordingLocked():
        // Nothing was held, so there is no hint to hold it longer.
        _$hints = true;
        _applyToMine(const RecordIntent.stopToPreview());
      case RecordPhase():
        break;
    }
  }

  /// Turns the held voice into a dictation, or begins one from idle. False when
  /// the session offers none now.
  bool _dictate() {
    final phase = _session.phase.value;
    if (phase is RecordPhase$Idle) {
      if (phase.kind != RecordKind.voice) {
        _session.switchKind(ownerKey, RecordKind.voice);
      }
    } else if (!_isMine) {
      return false;
    }
    return _session.dictate(ownerKey);
  }

  bool get _ownsSession => !_$disposed && _isMine;

  void _carryOut(List<RecordIntent> intents) {
    _$hints = intents.any((intent) => intent is RecordIntent$ShowHint);
    for (final intent in intents) {
      switch (intent) {
        case RecordIntent$Start():
          // What follows is about the recording that did not start.
          if (!start()) return;
        case RecordIntent$Dictate():
          if (!_dictate()) return;
        case RecordIntent$SwitchKind(:final kind):
          switchKind(kind);
        case RecordIntent$AskToDiscard():
          unawaited(_askToDiscard());
        case RecordIntent$Send():
          // Letting go of the button is no tap on send.
          if (value.phase
              case RecordPhase$Starting() || RecordPhase$RecordingHeld()) {
            _sentAt = null;
          } else {
            _sentAt = _clock();
          }
          _applyToMine(intent);
        case RecordIntent$Resume():
          unawaited(_resume());
        case RecordIntent$Lock() ||
            RecordIntent$StopToPreview() ||
            RecordIntent$Cancel() ||
            RecordIntent$Pause() ||
            RecordIntent$KeepText() ||
            RecordIntent$SendText() ||
            RecordIntent$SkipLastWords() ||
            RecordIntent$TogglePreview():
          _applyToMine(intent);
        case RecordIntent$ShowHint() || RecordIntent$OfferKinds():
          _request(intent);
      }
    }
  }

  void _request(RecordIntent intent) {
    _$requestListeners.tell((listener) => listener(intent));
  }

  /// The session is the app's: an intent never reaches another's recording.
  void _applyToMine(RecordIntent intent) {
    if (!_ownsSession) return;
    _$ends = switch (intent) {
      RecordIntent$Send() || RecordIntent$StopToPreview() => true,
      _ => false,
    };
    intent.applyTo(_session, ownerKey: ownerKey);
    _$ends = false;
    if (intent is RecordIntent$Lock &&
        _session.phase.value is RecordPhase$Starting) {
      _$locksAtStart = true;
      _refresh();
    }
  }

  /// Goes on recording. From a take that was cut the user is told once that
  /// the rest is dropped.
  Future<void> _resume() async {
    if (value.phase case RecordPhase$Preview(:final take)) {
      if (take.trim != null && isHintDue(RecordHint.trim)) {
        if (!await _ask(ChatRecordQuestion.trim)) return;
        takeHint(RecordHint.trim);
      }
      _learnHint(RecordHint.pause);
    }
    _applyToMine(const RecordIntent.resume());
  }

  Future<void> _askToDiscard() async {
    if (await _ask(ChatRecordQuestion.discard)) {
      _applyToMine(const RecordIntent.cancel());
    }
  }
}
