import 'dart:async';

import 'package:chat_ui/src/listeners/controller_listeners.dart';
import 'package:chat_ui/src/view_once/view_once_playback.dart';
import 'package:chat_ui/src/view_once/view_once_policy.dart';
import 'package:chat_ui/src/view_once/view_once_request.dart';
import 'package:chat_ui/src/view_once/view_once_seams.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart'
    show ContentOpened, ContentOpenedMoment;
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart'
    show MediaItemPlayback, MediaPlaybackLevel;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';

/// A view-once item from the tap on its row to the end of its surface, with no
/// widget: one [ViewOnceState] out, and what the user does on it.
///
/// It plays with a small player of its own, by the app's [PlayerBackend]. The
/// shared player, its queues, the player bar and the system's controls never
/// hear of it; whatever else sounds makes room by the [SoundArbiter].
///
/// ```dart
/// final once = ViewOnceController(
///   backend: backend,
///   arbiter: arbiter,
///   policy: ViewOncePolicy.of(platform),
///   opened: contentOpened,
///   onSpent: chat.dropContentOf,
///   device: device,
/// );
/// if (await once.open(request) case ViewOnceOpening$Refused(:final reason)) {
///   denials.show(reason);
/// }
/// ```
///
/// ## What the user does
///
/// | Call | Shown | Leaving, closed |
/// | --- | --- | --- |
/// | [open] | ignored | leaving: ignored; closed: opens it, or tells why not |
/// | [close] | closes | – |
/// | [back] | asks or closes, by the policy; closes an open question | – |
/// | [keepPlaying] | closes an open question | – |
/// | [pressOutside] | closes, where the policy says so | – |
/// | [resume] | goes on with a held item | – |
///
/// There is no pause, no seek, no speed: [playback], which the rows of the
/// surface read, ignores them all.
///
/// ## Opened and spent
///
/// The play tells [ContentOpened] its moments, as the shared player's does.
/// Once, and only for a message [ViewOncePolicy.counts], `onSpent` hears that its
/// content goes: the host maps the message again without it, and its row
/// stays. An item that never sounded because it could not is not spent.
///
/// ## Leaving
///
/// It closes by itself when the player says it has ended, however long the
/// message says it is. As it closes before that it falls silent at once and is [ViewOnceState.leaving]. Its
/// last frame and its place at the arbiter stay until the skin calls [left],
/// so what was paused for it comes back when the surface has gone. After
/// [dispose] every call is a silent no-op.
final class ViewOnceController implements ValueListenable<ViewOnceState> {
  /// Plays with [backend], asks [arbiter] for the sound and follows [policy].
  ///
  /// [hints] counts how often the user was told that an item plays once;
  /// without one it is counted until the controller goes.
  ViewOnceController({
    required PlayerBackend backend,
    required SoundArbiter arbiter,
    required this.policy,
    required ContentOpened opened,
    required ValueChanged<ViewOnceRequest> onSpent,
    ViewOnceDevice device = const ViewOnceDevice$None(),
    ViewOnceHintStore? hints,
    this.level,
  }) : _backend = backend,
       _arbiter = arbiter,
       _opened = opened,
       _onSpent = onSpent,
       _device = device,
       _hints = hints ?? ViewOnceHintStore$Memory();

  /// The rules; another one is for the next item.
  ViewOncePolicy policy;

  /// How loud the open item is, for the row that shows it; null when nothing
  /// tells it.
  final ValueListenable<MediaPlaybackLevel?>? level;

  final PlayerBackend _backend;
  final SoundArbiter _arbiter;
  final ContentOpened _opened;
  final ValueChanged<ViewOnceRequest> _onSpent;
  final ViewOnceDevice _device;
  final ViewOnceHintStore _hints;

  final ControllerValue<ViewOnceState> _$state = ControllerValue(
    const ViewOnceState.closed(),
  );

  /// What the rows on the surface read: the open item, and nothing that can
  /// be done with it.
  late final MediaItemPlayback playback = _playback;
  late final ViewOncePlayback _playback = ViewOncePlayback(this);

  _Play? _play;
  Timer? _hintTimer;
  bool _isOpening = false;

  /// Whether [dispose] was called.
  bool get isDisposed => _isDisposed;
  bool _isDisposed = false;

  @override
  ViewOnceState get value => _$state.value;

  ViewOnceState$Shown? get _shown => switch (value) {
    final ViewOnceState$Shown shown when !_isDisposed => shown,
    _ => null,
  };

  /// What the small player tells, its picture with it; null while the surface
  /// is closed.
  ValueListenable<PlayerState>? get player => _play?.engine.state;

  /// Where the item is now; read while painting.
  Duration get position => _play?.engine.position ?? Duration.zero;

  /// How long the open item is, or null.
  Duration? get duration => switch (_play) {
    final play? =>
      play.engine.state.value.duration ??
          play.request.entry.item.descriptor.duration,
    null => null,
  };

  /// The share of the item that was played, 0 to 1; read while painting.
  double get progress => switch (duration) {
    final length? when length > Duration.zero =>
      (position.inMicroseconds / length.inMicroseconds).clamp(0.0, 1.0),
    _ => 0,
  };

  // --- What the user asks ---

  /// Opens [request], or says why it does not. While another one is open or on
  /// its way it is ignored: a second tap does nothing.
  Future<ViewOnceOpening> open(ViewOnceRequest request) async {
    if (_isDisposed || _isOpening || value is! ViewOnceState$Closed) {
      return const ViewOnceOpening.ignored();
    }
    if (policy.place == ViewOncePlace.elsewhere) {
      return const ViewOnceOpening.refused(ViewOnceRefusal.elsewhereOnly);
    }
    if (policy.refusesRecorded && _device.isScreenRecorded) {
      return const ViewOnceOpening.refused(ViewOnceRefusal.screenRecorded);
    }
    if (policy.refusesSilent.covers(isIncoming: request.isIncoming)) {
      _isOpening = true;
      final double? volume;
      try {
        volume = await _device.readVolume();
      } finally {
        _isOpening = false;
      }
      if (_isDisposed) return const ViewOnceOpening.ignored();
      if (volume != null && volume <= 0) {
        _device.showVolume();
        return const ViewOnceOpening.refused(ViewOnceRefusal.soundOff);
      }
    }
    return switch (_open(request)) {
      final reason? => ViewOnceOpening.refused(reason),
      null => const ViewOnceOpening.opened(),
    };
  }

  ViewOnceRefusal? _open(ViewOnceRequest request) {
    final play = _Play(
      request,
      policy,
      _backend.create(
        request.entry.item.descriptor.key.mediaKey,
        use: PlayerEngineUse(
          hasPicture: request.isRound,
          playsInBackground: policy.playsInBackground,
        ),
      ),
    );
    final refusal = _file(play);
    if (refusal != null) {
      play.engine.dispose();
      return refusal;
    }
    _play = play;
    _device.guard(
      isHidden: policy.hidesFromScreenshots,
      staysAwake: policy.keepsAwake,
    );
    if (policy.closesAtScreenshot.covers(isPersonal: request.isPersonal)) {
      _device.addScreenshotListener(_onScreenshot);
    }
    _$state.value = ViewOnceState.shown(request);
    _tell(play, ContentOpenedMoment.asked);
    play.engine.state.addListener(_onEngine);
    play.engine.prepare();
    _follow();
    _scheduleHint(request);
    return null;
  }

  /// Closes the surface: the close button, or "delete" to the question.
  void close() => _close(ViewOnceEnd.closed);

  /// A back, or Escape.
  void back() {
    final shown = _shown;
    if (shown == null) return;
    if (shown.isAsking) return keepPlaying();
    if (_play!.policy.asksOnBack.covers(isIncoming: shown.request.isIncoming)) {
      _$state.value = shown.copyWith(isAsking: true);
    } else {
      close();
    }
  }

  /// The user does not want to close it after all.
  void keepPlaying() {
    if (_shown case final shown?) {
      _$state.value = shown.copyWith(isAsking: false);
    }
  }

  /// A press beside the message.
  void pressOutside() {
    final shown = _shown;
    if (shown == null) return;
    if (_play!.policy.closesOutside.covers(
      isIncoming: shown.request.isIncoming,
    )) {
      close();
    }
  }

  /// Goes on with an item the system held, once the sound is free; says why it
  /// cannot.
  ViewOnceRefusal? resume() {
    final play = _play;
    if (_shown?.phase != ViewOncePhase.held || play == null) return null;
    switch (play.sound?.verdict) {
      case SoundVerdict$GoOn() || SoundVerdict$GoOnAtLevel():
        play
          ..isHeld = false
          ..engine.play()
          ..sound!.answer(SoundAnswer.done);
      case SoundVerdict$Pause(after: SoundAfter.nothing) ||
          SoundVerdict$Refused() ||
          null:
        play.sound?.dispose();
        final refusal = _file(play);
        if (refusal != null) return refusal;
        play.isHeld = false;
        _follow();
      case SoundVerdict$Pause() || SoundVerdict$Stop() || SoundVerdict$Wait():
        break;
    }
    _onEngine();
    return null;
  }

  /// The user has seen the hint.
  void hideHint() {
    _hintTimer?.cancel();
    _hintTimer = null;
    if (_shown case final shown?) {
      _$state.value = shown.copyWith(isHintShown: false);
    }
  }

  /// The message is not there any more.
  void gone() => _close(ViewOnceEnd.gone);

  /// The surface has left the screen: the player and its place at the arbiter
  /// go.
  void left() {
    if (_isDisposed || value is! ViewOnceState$Leaving) return;
    final play = _takePlay();
    // The picture leaves its rows before its player goes.
    _$state.value = const ViewOnceState.closed();
    play?.release();
  }

  // --- The sound ---

  /// Files the sound of [play]; the reason when it is refused at once.
  ViewOnceRefusal? _file(_Play play) {
    final handle = _arbiter.file(
      SoundClaim(
        play.request.isRound ? play.policy.roundSound : play.policy.voiceSound,
      ),
      onVerdict: (_) {
        if (identical(_play, play)) _follow();
      },
      onOutput: (output) {
        if (identical(_play, play)) play.engine.setOutput(output);
      },
    );
    play.sound = handle;
    if (handle.verdict case SoundVerdict$Refused(:final reason)) {
      return _refusalOf(reason);
    }
    handle.outputId = play.engine.soundOutput;
    if (handle.output != const SoundOutput.system()) {
      play.engine.setOutput(handle.output);
    }
    return null;
  }

  static ViewOnceRefusal _refusalOf(SoundRefusal reason) => switch (reason) {
    SoundRefusal.callInProgress => ViewOnceRefusal.callActive,
    SoundRefusal.microphoneTaken => ViewOnceRefusal.microphoneTaken,
    SoundRefusal.activationFailed => ViewOnceRefusal.activationFailed,
  };

  /// Does what the verdict says.
  void _follow() {
    final play = _play;
    final sound = play?.sound;
    if (play == null || sound == null) return;
    // It is silent already, and stays so until it has left.
    if (_shown == null) {
      if (!sound.isOver) sound.answer(SoundAnswer.silent);
      return;
    }
    void sounds(double level, Duration fade, {required bool plays}) {
      play.engine.setVolume(level, over: fade);
      play.isHeld = !plays;
      if (plays) play.engine.play();
    }

    switch (sound.verdict) {
      case SoundVerdict$GoOn(:final playing, :final fade):
        sounds(1, fade, plays: playing);
      case SoundVerdict$GoOnAtLevel(:final level, :final fade):
        // A level is no leave to go on for one that is held.
        sounds(level, fade, plays: !play.isHeld);
      case SoundVerdict$Pause():
        play
          ..isHeld = true
          ..engine.pause();
        sound.answer(SoundAnswer.done);
      case SoundVerdict$Stop():
        _close(ViewOnceEnd.stopped);
        sound.answer(SoundAnswer.done);
      case SoundVerdict$Refused(:final reason):
        _close(ViewOnceEnd.failed, refusal: _refusalOf(reason));
      case SoundVerdict$Wait():
        break;
    }
    _onEngine();
  }

  // --- The player ---

  void _onEngine() {
    final play = _play;
    final shown = _shown;
    if (play == null || shown == null) return;
    final engine = play.engine.state.value;
    play.sound?.outputId = play.engine.soundOutput;
    if (engine.isRefused) {
      play.sound?.answer(SoundAnswer.refused);
      return;
    }
    switch (engine.phase) {
      case PlayerPhase.failed:
        _close(ViewOnceEnd.failed, refusal: ViewOnceRefusal.unplayable);
        return;
      case PlayerPhase.ended:
        _close(ViewOnceEnd.finished);
        return;
      case PlayerPhase.idle ||
          PlayerPhase.preparing ||
          PlayerPhase.ready ||
          PlayerPhase.buffering:
        break;
    }
    final phase = switch (engine.phase) {
      _ when play.isHeld => ViewOncePhase.held,
      PlayerPhase.ready when engine.playing => ViewOncePhase.playing,
      _ => ViewOncePhase.loading,
    };
    _$state.value = shown.copyWith(phase: phase);
    if (phase == ViewOncePhase.playing && !play.hasSounded) {
      play.hasSounded = true;
      _tell(play, ContentOpenedMoment.playing);
      if (play.policy.consumes == ViewOnceConsume.playing) _spend(play);
    }
    if (play.hasSounded && !play.hasMoved && position > Duration.zero) {
      play.hasMoved = true;
      _tell(play, ContentOpenedMoment.progressed);
    }
  }

  void _onScreenshot() => _close(ViewOnceEnd.screenshot);

  void _tell(_Play play, ContentOpenedMoment moment) {
    final entry = play.request.entry;
    unawaited(
      _opened.reached(
        moment,
        (chat: entry.chat, id: entry.messageId),
        incoming: play.counts,
        opened: entry.isOpened,
      ),
    );
  }

  void _spend(_Play play) {
    if (play.isSpent || !play.counts) return;
    play.isSpent = true;
    _onSpent(play.request);
  }

  // --- The end ---

  void _close(ViewOnceEnd end, {ViewOnceRefusal? refusal}) {
    final play = _play;
    if (_shown == null || play == null) return;
    _hintTimer?.cancel();
    _hintTimer = null;
    final spends = switch (end) {
      ViewOnceEnd.gone => false,
      ViewOnceEnd.failed =>
        play.hasSounded && refusal == ViewOnceRefusal.unplayable,
      ViewOnceEnd.finished ||
      ViewOnceEnd.closed ||
      ViewOnceEnd.screenshot ||
      ViewOnceEnd.stopped => play.policy.consumes == ViewOnceConsume.closing,
    };
    _$state.value = ViewOnceState.leaving(
      play.request,
      end: end,
      isSpent: play.isSpent || spends && play.counts,
      refusal: refusal,
    );
    play.engine.state.removeListener(_onEngine);
    // At its end the last sounds may still be on their way out of the device.
    if (end != ViewOnceEnd.finished) play.engine.pause();
    if (spends) _spend(play);
  }

  /// Ends the open item but its player: the device's guard and the hint go.
  _Play? _takePlay() {
    final play = _play;
    if (play == null) return null;
    _play = null;
    _hintTimer?.cancel();
    _hintTimer = null;
    play.engine.state.removeListener(_onEngine);
    _device
      ..removeScreenshotListener(_onScreenshot)
      ..release();
    return play;
  }

  // --- The hint ---

  void _scheduleHint(ViewOnceRequest request) {
    final rule = policy.hint;
    final ViewOnceRequest(:isRound, :isIncoming) = request;
    if (request.isOwnChat && !rule.inOwnChat) return;
    if (rule.times case final times?
        when _hints.timesOf(isRound: isRound, isIncoming: isIncoming) >=
            times) {
      return;
    }
    void show() {
      final shown = _shown;
      if (shown == null) return;
      _hints.shown(isRound: isRound, isIncoming: isIncoming);
      _$state.value = shown.copyWith(isHintShown: true);
      _hintTimer = switch (rule.stays) {
        final stays? => Timer(stays, hideHint),
        null => null,
      };
    }

    if (rule.delay == Duration.zero) return show();
    _hintTimer = Timer(rule.delay, show);
  }

  @override
  void addListener(VoidCallback listener) => _$state.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _$state.removeListener(listener);

  /// The surface is not needed any more: an open item falls silent, and is
  /// spent no further.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    final play = _takePlay();
    _playback.dispose();
    play?.release();
    _$state.dispose();
  }
}

/// One open item.
final class _Play {
  _Play(this.request, this.policy, this.engine);

  final ViewOnceRequest request;

  /// The rules it was opened under.
  final ViewOncePolicy policy;
  final PlayerEngine engine;
  SoundHandle? sound;

  /// Whether being played here counts as being opened.
  late final bool counts = policy.counts.covers(isIncoming: request.isIncoming);

  bool isHeld = false;
  bool hasSounded = false;
  bool hasMoved = false;
  bool isSpent = false;

  void release() {
    engine.dispose();
    sound?.dispose();
  }
}
