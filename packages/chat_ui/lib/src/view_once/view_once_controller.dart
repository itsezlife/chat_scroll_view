import 'dart:async';

import 'package:chat_ui/src/listeners/controller_listeners.dart';
import 'package:chat_ui/src/view_once/media_deadlines.dart';
import 'package:chat_ui/src/view_once/view_once_playback.dart';
import 'package:chat_ui/src/view_once/view_once_policy.dart';
import 'package:chat_ui/src/view_once/view_once_request.dart';
import 'package:chat_ui/src/view_once/view_once_seams.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart'
    show ContentOpened, ContentOpenedMoment, MediaCountdown;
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
/// | [toggleHint] | tells that it is seen once, or stops | – |
///
/// There is no pause, no seek, no speed: [playback], which the rows of the
/// surface read, ignores them all.
///
/// ## A photo or a video
///
/// A viewer shows it, and plays a video's sound as it does any other's: the
/// controller makes no player and asks for no sound. The viewer tells that the
/// picture is there with [arrived]; from then on it was seen, and its content
/// goes as the viewer closes. It tells with [playedThrough] that a video came
/// to its end. Where its rules differ is
/// [ViewOncePolicy.picture].
///
/// ## For some seconds
///
/// A photo or a video of so many seconds starts its [countdown] as it is seen,
/// and [onCounting] hears it; the one of a message the user sent, or opened
/// before, comes with the request and runs already. Its viewer closes at the
/// end of it, by [ViewOncePictureRules.timed]; closed before that, it keeps its
/// content.
///
/// | | [close] before the end | the end |
/// | --- | --- | --- |
/// | Its content | stays, the time goes on | is spent |
/// | A video that plays through | the same | plays on until [playedThrough] or [close] |
/// | One the user sent, not opened yet | stays | – |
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
    this.onCounting,
    this.isGone,
    DateTime Function() now = DateTime.now,
  }) : _backend = backend,
       _arbiter = arbiter,
       _opened = opened,
       _onSpent = onSpent,
       _device = device,
       _hints = hints ?? ViewOnceHintStore$Memory(),
       _now = now {
    _deadlines.addListener(_onDeadline);
  }

  /// The rules; another one is for the next item.
  ViewOncePolicy policy;

  /// How loud the open item is, for the row that shows it; null when nothing
  /// tells it.
  final ValueListenable<MediaPlaybackLevel?>? level;

  /// Hears that the time of an item that stays for some seconds began here,
  /// and when it ends: the host keeps it with the message, so it goes on
  /// after the viewer closed and over a restart.
  final void Function(ViewOnceRequest request, MediaCountdown countdown)?
  onCounting;

  /// Whether the content of a message went while its item is open here: someone
  /// else opened it, or the message was deleted. Asked at the end of a video's
  /// pass; null for a host that says so by [gone] alone.
  final bool Function(ViewOnceRequest request)? isGone;

  final DateTime Function() _now;

  /// The time now, by the clock the countdowns are in.
  DateTime now() => _now();

  /// The time the open item still has; null while none runs.
  MediaCountdown? get countdown => _play?.countdown;

  late final MediaDeadlines _deadlines = MediaDeadlines(now: _now);

  /// Whether the open item has run out of time and only plays on to its end.
  bool get isOverdue => countdown?.isOverAt(_now()) ?? false;

  /// The open video came to its end. One seen once closes, by
  /// [ViewOncePictureRules.closesPlayedThrough]; one whose time is over does, by
  /// [ViewOnceVideoEnd.playsThrough]. While it is still shown afterwards the
  /// viewer starts it again.
  void playedThrough() {
    final play = _play;
    if (play == null || _shown == null) return;
    play.isPlayedThrough = true;
    final ViewOnceRequest(:isTimed) = play.request;
    if (isTimed) return _onDeadline();
    if (play.policy.picture.closesPlayedThrough &&
        (play.counts || play.isGone || (isGone?.call(play.request) ?? false))) {
      _close(ViewOnceEnd.finished);
    }
  }

  // The seconds of the open item may be over.
  void _onDeadline() {
    final play = _play;
    final end = play?.countdown?.endsAt;
    if (play == null || end == null || !_deadlines.isPast(end)) return;
    final ViewOnceRequest(:kind) = play.request;
    if (kind == ViewOnceKind.video &&
        play.policy.picture.timed.video == ViewOnceVideoEnd.playsThrough &&
        play.hasStarted &&
        !play.isPlayedThrough) {
      return;
    }
    _close(ViewOnceEnd.expired);
  }

  // The time of the item of [play] starts now, where being looked at here
  // opens it.
  void _startCountdown(_Play play) {
    if (!play.counts || play.countdown != null) return;
    final ViewOnceRequest(:entry, :kind) = play.request;
    var countdown = MediaCountdown.of(entry.item.lifetime, openedAt: _now());
    if (countdown == null) return;
    if (duration case final length?
        when kind == ViewOnceKind.video &&
            play.policy.picture.timed.video == ViewOnceVideoEnd.lasts &&
            length > countdown.total) {
      countdown = MediaCountdown(
        endsAt: countdown.endsAt.add(length - countdown.total),
        total: length,
      );
    }
    play.countdown = countdown;
    onCounting?.call(play.request, countdown);
    _onDeadline();
  }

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

  /// How far the open item is from its row, as its surface tells: what else
  /// the row's bubble holds follows it (`ViewOnceRow`).
  ValueListenable<ViewOnceAway> get away => _$away;
  final ControllerValue<ViewOnceAway> _$away = ControllerValue(
    ViewOnceAway.home,
  );

  /// The surface has the item at [away] from its row.
  void moved(ViewOnceAway away) {
    if (!_isDisposed) _$away.value = away;
  }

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

  /// Whether closing it now takes the content of its message, or already has:
  /// the picture has no row to go back to.
  bool get spendsAtClose => switch (_play) {
    _Play(request: ViewOnceRequest(isTimed: true)) => isOverdue,
    final play? => play.counts && play.hasStarted,
    null => false,
  };

  /// What the small player tells, its picture with it; null while the surface
  /// is closed, and for a photo or a video.
  ValueListenable<PlayerState>? get player => _play?.engine?.state;

  /// Where the item is now; read while painting.
  Duration get position => _play?.engine?.position ?? Duration.zero;

  /// How long the open item is, or null.
  Duration? get duration => switch (_play) {
    final play? =>
      play.engine?.state.value.duration ??
          play.request.entry.item.descriptor.duration,
    null => null,
  };

  /// The share of the item that was played, or of its seconds that are over,
  /// 0 to 1; read while painting.
  double get progress => switch (duration) {
    _ when countdown != null => 1 - countdown!.shareAt(_now()),
    _ when _play?.request.isTimed ?? false => 0,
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
    if (request.countdown?.isOverAt(_now()) ?? false) {
      return const ViewOnceOpening.ignored();
    }
    if (policy.refusesRecorded && _device.isScreenRecorded) {
      return const ViewOnceOpening.refused(ViewOnceRefusal.screenRecorded);
    }
    if (!request.kind.isPicture &&
        policy.refusesSilent.covers(isIncoming: request.isIncoming)) {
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
    final isPicture = request.kind.isPicture;
    final play = _Play(
      request,
      policy,
      isPicture
          ? null
          : _backend.create(
              request.entry.item.descriptor.key.mediaKey,
              use: PlayerEngineUse(
                hasPicture: request.isRound,
                playsInBackground: policy.playsInBackground,
              ),
            ),
    );
    if (play.engine case final engine?) {
      if (_file(play, engine) case final refusal?) {
        engine.dispose();
        return refusal;
      }
    }
    _play = play;
    _$away.value = ViewOnceAway.home;
    _device.guard(
      isHidden: policy.hidesFromScreenshots,
      staysAwake: policy.keepsAwake,
    );
    final closesAtScreenshot = isPicture
        ? policy.picture.closesAtScreenshot
        : policy.closesAtScreenshot;
    if (closesAtScreenshot.covers(isPersonal: request.isPersonal)) {
      _device.addScreenshotListener(_onScreenshot);
    }
    _$state.value = ViewOnceState.shown(request);
    _onDeadline();
    if (play.engine case final engine?) {
      _tell(play, ContentOpenedMoment.asked);
      engine.state.addListener(_onEngine);
      engine.prepare();
      _follow();
      _scheduleHint(request);
    }
    return null;
  }

  /// The picture of a photo or a video is on the screen: from now on it was
  /// seen. An item with a sound tells that by its player.
  void arrived() {
    final play = _play;
    final shown = _shown;
    if (play == null || shown == null) return;
    if (play.engine != null || play.hasStarted) return;
    play.hasStarted = true;
    _startCountdown(play);
    _$state.value = shown.copyWith(phase: ViewOncePhase.playing);
    for (final moment in ContentOpenedMoment.values) {
      _tell(play, moment);
    }
    _scheduleHint(play.request);
  }

  /// Closes the surface: the close button, or "delete" to the question.
  void close() => _close(ViewOnceEnd.closed);

  /// A back, or Escape.
  void back() {
    final shown = _shown;
    if (shown == null) return;
    if (shown.isAsking) return keepPlaying();
    final ViewOnceRequest(:kind, :isIncoming) = shown.request;
    if (!kind.isPicture &&
        _play!.policy.asksOnBack.covers(isIncoming: isIncoming)) {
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
    final engine = play?.engine;
    if (play == null || engine == null) return null;
    if (_shown?.phase != ViewOncePhase.held) return null;
    switch (play.sound?.verdict) {
      case SoundVerdict$GoOn() || SoundVerdict$GoOnAtLevel():
        play
          ..isHeld = false
          ..sound!.answer(SoundAnswer.done);
        engine.play();
      case SoundVerdict$Pause(after: SoundAfter.nothing) ||
          SoundVerdict$Refused() ||
          null:
        play.sound?.dispose();
        final refusal = _file(play, engine);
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

  /// Tells that the item is seen once, or stops telling it: a press on the
  /// viewer's mark.
  void toggleHint() {
    final shown = _shown;
    if (shown == null || shown.request.isTimed) return;
    if (shown.isHintShown) return hideHint();
    _hintTimer?.cancel();
    _showHint(_hintRuleOf(shown.request));
  }

  /// The message is not there any more.
  ///
  /// The viewer of a photo or a video stays, but by
  /// [ViewOncePictureRules.closesWhenGone]: the row is gone, what is being
  /// looked at is not. A video's closes at the end of the pass, by
  /// [ViewOncePictureRules.closesPlayedThrough].
  void gone() {
    final play = _play;
    if (play == null) return;
    play.isGone = true;
    if (play.engine == null && !play.policy.picture.closesWhenGone) return;
    _close(ViewOnceEnd.gone);
  }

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
  ViewOnceRefusal? _file(_Play play, PlayerEngine engine) {
    final handle = _arbiter.file(
      SoundClaim(
        play.request.isRound ? play.policy.roundSound : play.policy.voiceSound,
      ),
      onVerdict: (_) {
        if (identical(_play, play)) _follow();
      },
      onOutput: (output) {
        if (identical(_play, play)) engine.setOutput(output);
      },
    );
    play.sound = handle;
    if (handle.verdict case SoundVerdict$Refused(:final reason)) {
      return _refusalOf(reason);
    }
    handle.outputId = engine.soundOutput;
    if (handle.output != const SoundOutput.system()) {
      engine.setOutput(handle.output);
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
    final engine = play?.engine;
    if (play == null || sound == null || engine == null) return;
    // It is silent already, and stays so until it has left.
    if (_shown == null) {
      if (!sound.isOver) sound.answer(SoundAnswer.silent);
      return;
    }
    void sounds(double level, Duration fade, {required bool plays}) {
      engine.setVolume(level, over: fade);
      play.isHeld = !plays;
      if (plays) engine.play();
    }

    switch (sound.verdict) {
      case SoundVerdict$GoOn(:final playing, :final fade):
        sounds(1, fade, plays: playing);
      case SoundVerdict$GoOnAtLevel(:final level, :final fade):
        // A level is no leave to go on for one that is held.
        sounds(level, fade, plays: !play.isHeld);
      case SoundVerdict$Pause():
        play.isHeld = true;
        engine.pause();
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
    final player = play?.engine;
    if (play == null || shown == null || player == null) return;
    final engine = player.state.value;
    play.sound?.outputId = player.soundOutput;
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
    if (phase == ViewOncePhase.playing && !play.hasStarted) {
      play.hasStarted = true;
      _tell(play, ContentOpenedMoment.playing);
      if (play.policy.consumes == ViewOnceConsume.playing) _spend(play);
    }
    if (play.hasStarted && !play.hasMoved && position > Duration.zero) {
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
    final isTimed = play.request.isTimed;
    final spends = switch (end) {
      _ when isTimed => play.countdown?.isOverAt(_now()) ?? false,
      ViewOnceEnd.gone => false,
      ViewOnceEnd.failed =>
        play.hasStarted && refusal == ViewOnceRefusal.unplayable,
      ViewOnceEnd.expired ||
      ViewOnceEnd.finished ||
      ViewOnceEnd.closed ||
      ViewOnceEnd.screenshot ||
      ViewOnceEnd.stopped =>
        play.engine == null
            ? play.hasStarted
            : play.policy.consumes == ViewOnceConsume.closing,
    };
    _$state.value = ViewOnceState.leaving(
      play.request,
      end: end,
      isSpent: play.isSpent || spends && (play.counts || isTimed),
      refusal: refusal,
    );
    play.engine?.state.removeListener(_onEngine);
    // At its end the last sounds may still be on their way out of the device.
    if (end != ViewOnceEnd.finished) play.engine?.pause();
    if (spends) _spend(play);
  }

  /// Ends the open item but its player: the device's guard and the hint go.
  _Play? _takePlay() {
    final play = _play;
    if (play == null) return null;
    _play = null;
    _hintTimer?.cancel();
    _hintTimer = null;
    play.engine?.state.removeListener(_onEngine);
    _deadlines.forget();
    _device
      ..removeScreenshotListener(_onScreenshot)
      ..release();
    return play;
  }

  // --- The hint ---

  ViewOnceHintRule _hintRuleOf(ViewOnceRequest request) =>
      request.kind.isPicture ? policy.picture.hint : policy.hint;

  void _scheduleHint(ViewOnceRequest request) {
    if (request.isTimed) return;
    final rule = _hintRuleOf(request);
    final ViewOnceRequest(:kind, :isIncoming) = request;
    if (request.isOwnChat && !rule.inOwnChat) return;
    if (rule.times case final times?
        when _hints.timesOf(kind: kind, isIncoming: isIncoming) >= times) {
      return;
    }
    if (rule.delay == Duration.zero) return _showHint(rule);
    _hintTimer = Timer(rule.delay, () => _showHint(rule));
  }

  void _showHint(ViewOnceHintRule rule) {
    final shown = _shown;
    if (shown == null) return;
    final ViewOnceRequest(:kind, :isIncoming) = shown.request;
    _hints.shown(kind: kind, isIncoming: isIncoming);
    _$state.value = shown.copyWith(isHintShown: true);
    _hintTimer = switch (rule.stays) {
      final stays? => Timer(stays, hideHint),
      null => null,
    };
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
    _deadlines.dispose();
    _playback.dispose();
    play?.release();
    _$state.dispose();
    _$away.dispose();
  }
}

/// One open item.
final class _Play {
  _Play(this.request, this.policy, this.engine);

  final ViewOnceRequest request;

  /// The rules it was opened under.
  final ViewOncePolicy policy;

  /// Its small player; null for a photo or a video, which its viewer plays.
  final PlayerEngine? engine;
  SoundHandle? sound;

  /// The seconds it has once it was opened; null while they do not run.
  late MediaCountdown? countdown = request.countdown;

  /// Whether being played here counts as being opened.
  late final bool counts = policy.counts.covers(isIncoming: request.isIncoming);

  bool isHeld = false;

  /// Whether it was heard, or seen.
  bool hasStarted = false;
  bool hasMoved = false;
  bool isSpent = false;

  /// Whether the video came to its end once.
  bool isPlayedThrough = false;

  /// Whether its message is not there any more.
  bool isGone = false;

  void release() {
    engine?.dispose();
    sound?.dispose();
  }
}
