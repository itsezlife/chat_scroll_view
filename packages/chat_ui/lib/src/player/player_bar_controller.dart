import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/src/listeners/controller_listeners.dart';
import 'package:chat_ui/src/listeners/derived_value.dart';
import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/player_controls.dart';
import 'package:chat_ui/src/player/player_speed_button.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_player/mpx_player.dart';

/// Where a press on the player bar goes.
@immutable
sealed class PlayerBarDestination {
  const PlayerBarDestination(this.item);

  /// To [item] in its chat: its key names the chat, the account and the
  /// message.
  const factory PlayerBarDestination.item(PlaybackItem item) =
      PlayerBarDestination$Item;

  /// To the full player over [item].
  const factory PlayerBarDestination.player(PlaybackItem item) =
      PlayerBarDestination$Player;

  /// The item that was pressed.
  final PlaybackItem item;

  @override
  bool operator ==(Object other) =>
      other is PlayerBarDestination &&
      other.runtimeType == runtimeType &&
      other.item == item;

  @override
  int get hashCode => Object.hash(runtimeType, item);

  @override
  String toString() => switch (this) {
    PlayerBarDestination$Item() => 'PlayerBarDestination.item($item)',
    PlayerBarDestination$Player() => 'PlayerBarDestination.player($item)',
  };
}

/// See [PlayerBarDestination.item].
final class PlayerBarDestination$Item extends PlayerBarDestination {
  /// To [item] in its chat.
  const PlayerBarDestination$Item(super.item);
}

/// See [PlayerBarDestination.player].
final class PlayerBarDestination$Player extends PlayerBarDestination {
  /// To the full player over [item].
  const PlayerBarDestination$Player(super.item);
}

/// Looks up what the host knows of an item, as it changes; null in it while
/// nothing is known.
typedef PlayerBarFactsOf =
    ValueListenable<PlayerBarFacts?> Function(PlaybackItem item);

/// Whether a screen's bar shows an item.
typedef PlayerBarFilter = bool Function(PlaybackItem item);

/// Asks the host whether [action] on [item] may happen, at once or later.
typedef PlayerBarVeto =
    FutureOr<bool> Function(PlayerBarAction action, PlaybackItem item);

/// The player bar, with no widget: the shared player in, one [PlayerBarState]
/// out, and what the user does on it.
///
/// The bar shows the same item on every screen. A screen gives its own
/// [filter], hides the bar for a while with [isSuppressed], and may refuse an
/// action by `mayAct`; none of them changes what the bar says of an item. The
/// player is the host's and is not disposed here.
///
/// ```dart
/// final bar = PlayerBarController(
///   player: player,
///   policy: PlayerBarPolicy.of(platform),
///   factsOf: messages.playerFactsOf,
///   mayAct: chat.mayLeave,
/// )..addOpenListener(router.openFromPlayer);
/// ```
///
/// ## What the user does
///
/// | Call | Playing, loading | Paused | Failed |
/// | --- | --- | --- | --- |
/// | [toggle] | pauses | plays | tries again |
/// | [next], [previous] | goes there, where the policy has a way | the same | the same |
/// | [close] | ends the shown slot, or both | the same | the same |
/// | [open] | tells where the text leads | the same | the same |
///
/// While the bar is hidden every call does nothing. An action in
/// [PlayerBarPolicy.asks] waits for the host's answer, one question at a
/// time: a burst of presses asks once. An answer that comes after the item
/// has gone closes the slot, opens the item that was pressed, and leaves
/// anything else.
///
/// ## Listeners
///
/// [addListener] hears [value] change; a position that moves changes nothing,
/// so a line reads [position] while painting, and [addMoveListener] hears that
/// somebody moved it. [addOpenListener] hears where
/// the user wants to go, [addNoticeListener] what to tell them and
/// [addSpeedMenuListener] that the speed menu opens. A listener added twice
/// hears once. After [dispose] every call is a silent no-op.
final class PlayerBarController
    implements ValueListenable<PlayerBarState>, PlayerControls {
  /// The bar over [player].
  ///
  /// [factsOf] looks up what the host knows of an item, by its key. [mayAct]
  /// is asked before the actions in [PlayerBarPolicy.asks]; without it all of
  /// them happen.
  ///
  /// [hint] reads what the user has seen of the hint to hold the speed
  /// button, at each press, so a host may bring its record later; [onHint]
  /// hears what to keep from now on. Without [hint] each bar counts for
  /// itself.
  ///
  /// [random] gives the hint's chance, from 0 to 1, and [clock] a time that
  /// never goes back, for tests.
  PlayerBarController({
    required SharedPlayer player,
    required PlayerBarPolicy policy,
    required PlayerBarFactsOf factsOf,
    PlayerBarFilter? filter,
    PlayerBarVeto? mayAct,
    ValueGetter<PlayerBarHintRecord>? hint,
    ValueChanged<PlayerBarHintRecord>? onHint,
    ValueGetter<double>? random,
    ValueGetter<Duration>? clock,
  }) : _player = player,
       _policy = policy,
       _factsOf = factsOf,
       _mayAct = mayAct,
       _readHint = hint,
       _onHint = onHint,
       _random = random ?? math.Random().nextDouble,
       _clock = clock ?? _elapsed,
       _filter = filter {
    _speed = PlayerSpeedButton(
      rule: () => _policy.speed,
      read: () => switch (_shown) {
        final shown? when shown.controls.contains(PlayerBarControl.speed) =>
          shown.speed,
        _ => null,
      },
      write: (speed) => _slot?.setSpeed(speed),
      onNotice: (notice) =>
          _noticeListeners.tell((listener) => listener(notice)),
      onMenu: () => _speedMenuListeners.tell((listener) => listener()),
      onChanged: _refresh,
      readOther: () => _slot?.otherSpeed ?? 1,
    );
    for (final source in _sources) {
      source.addListener(_refresh);
    }
    _refresh();
  }

  final SharedPlayer _player;
  final PlayerBarFactsOf _factsOf;
  final PlayerBarVeto? _mayAct;
  final ValueChanged<PlayerBarHintRecord>? _onHint;
  final ValueGetter<double> _random;
  final ValueGetter<Duration> _clock;
  late final PlayerSpeedButton _speed;
  final ValueGetter<PlayerBarHintRecord>? _readHint;

  /// What this bar counted, for a host that keeps none.
  PlayerBarHintRecord _ownHint = const PlayerBarHintRecord();

  static final Stopwatch _stopwatch = Stopwatch()..start();
  static Duration _elapsed() => _stopwatch.elapsed;

  final ControllerValue<PlayerBarState> _$state = ControllerValue(
    const PlayerBarState.hidden(),
  );
  final ControllerListeners<ValueChanged<PlayerBarDestination>> _openListeners =
      ControllerListeners();
  final ControllerListeners<ValueChanged<PlayerBarNotice>> _noticeListeners =
      ControllerListeners();
  final ControllerListeners<VoidCallback> _speedMenuListeners =
      ControllerListeners();
  final ControllerListeners<VoidCallback> _moveListeners =
      ControllerListeners();

  /// The slot the bar shows, null while it is hidden.
  PlaybackSlot? _slot;
  PlaybackItem? _shownItem;

  /// What is known of the shown item.
  ValueListenable<PlayerBarFacts?>? _facts;

  List<Listenable> get _sources => [
    _player.foremost,
    _player.voice.state,
    _player.music.state,
  ];

  @override
  PlayerBarState get value => _$state.value;

  PlayerBarState$Shown? get _shown => switch (value) {
    final PlayerBarState$Shown shown when !_isDisposed => shown,
    _ => null,
  };

  @override
  PlayerReading? get reading => _shown;

  @override
  PlayerBarSpeedRule? get speedRule => _policy.speed;

  /// Whether [dispose] was called.
  bool get isDisposed => _isDisposed;
  bool _isDisposed = false;

  /// Where the shown item is now, or where the user holds it; read while
  /// painting.
  @override
  Duration get position => _seekPosition ?? _slot?.position ?? Duration.zero;

  /// The rules; another one takes effect at once, as when the window changes
  /// its width or the user its pointer.
  PlayerBarPolicy get policy => _policy;
  PlayerBarPolicy _policy;
  set policy(PlayerBarPolicy value) {
    _policy = value;
    _refresh();
  }

  /// Which items the screen's bar shows; null for all. An item left out hides
  /// the bar, also over music that plays under it.
  PlayerBarFilter? get filter => _filter;
  PlayerBarFilter? _filter;
  set filter(PlayerBarFilter? value) {
    _filter = value;
    _refresh();
  }

  /// The recorded take that is heard before it is sent
  /// (`RecordPreviewSlot`), or null. While it holds one the bar shows it in
  /// front of the player: with play and pause, its line and the close, which
  /// asks nobody and leaves the player alone. The slot is the host's.
  PlaybackSlot? get preview => _preview;
  PlaybackSlot? _preview;
  set preview(PlaybackSlot? value) {
    if (_isDisposed || identical(value, _preview)) return;
    _preview?.state.removeListener(_refresh);
    _preview = value?..state.addListener(_refresh);
    _refresh();
  }

  bool get _isPreview => _slot != null && identical(_slot, _preview);

  /// Whether the screen hides the bar for now: a search, a picker.
  bool get isSuppressed => _isSuppressed;
  bool _isSuppressed = false;
  set isSuppressed(bool value) {
    _isSuppressed = value;
    _refresh();
  }

  @override
  void addListener(VoidCallback listener) => _$state.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _$state.removeListener(listener);

  @override
  void addMoveListener(VoidCallback listener) => _moveListeners.add(listener);

  @override
  void removeMoveListener(VoidCallback listener) =>
      _moveListeners.remove(listener);

  /// Hears where the user wants to go.
  void addOpenListener(ValueChanged<PlayerBarDestination> listener) =>
      _openListeners.add(listener);

  /// Stops [listener] from hearing it.
  void removeOpenListener(ValueChanged<PlayerBarDestination> listener) =>
      _openListeners.remove(listener);

  /// Hears what to tell the user: a new speed, a hint. It belongs on the
  /// surface the bar is on.
  @override
  void addNoticeListener(ValueChanged<PlayerBarNotice> listener) =>
      _noticeListeners.add(listener);

  /// Stops [listener] from hearing it.
  @override
  void removeNoticeListener(ValueChanged<PlayerBarNotice> listener) =>
      _noticeListeners.remove(listener);

  /// Hears that the speed menu opens.
  @override
  void addSpeedMenuListener(VoidCallback listener) =>
      _speedMenuListeners.add(listener);

  /// Stops [listener] from hearing it.
  @override
  void removeSpeedMenuListener(VoidCallback listener) =>
      _speedMenuListeners.remove(listener);

  /// Pauses what plays or loads, plays what is paused, tries again what
  /// failed.
  void toggle() {
    final (slot, item) = (_slot, _shownItem);
    if (slot == null) return;
    _act(PlayerBarAction.toggle, () {
      if (_shownItem == item) {
        slot.state.value.isOn ? slot.pause() : slot.play();
      }
    });
  }

  /// Goes to the next item, where the bar has a way there.
  void next() {
    final (slot, item) = (_slot, _shownItem);
    if (slot == null || !_canStep || !_shown!.hasNext) return;
    _act(PlayerBarAction.next, () {
      if (_shownItem == item) slot.next();
    });
  }

  /// Goes to the previous item, where the bar has a way there.
  void previous() {
    final (slot, item) = (_slot, _shownItem);
    if (slot == null || !_canStep || !_shown!.hasPrevious) return;
    _act(PlayerBarAction.previous, () {
      if (_shownItem == item) slot.previous();
    });
  }

  bool get _canStep {
    final shown = _shown;
    return shown != null &&
        (shown.canSwipe || shown.controls.contains(PlayerBarControl.next));
  }

  /// Ends what the bar shows, or everything, by the policy.
  void close() {
    final slot = _slot;
    if (slot == null) return;
    _act(PlayerBarAction.close, () {
      // The one behind first: it does not come into the bar.
      if (_policy.closes == PlayerBarCloses.everything && !_isPreview) {
        _slotBehind(slot).close();
      }
      slot.close();
    });
  }

  PlaybackSlot _slotBehind(PlaybackSlot slot) =>
      slot.kind == PlaybackSlotKind.voice ? _player.music : _player.voice;

  /// Sets the order the queue is played in, where the bar offers [order]; the
  /// active one again is the normal one.
  void chooseOrder(PlaybackOrder order) {
    final shown = _shown;
    if (shown == null) return;
    if (!_policy.kindOf(shown.item.kind).orders.contains(order)) return;
    _slot?.setOrder(shown.order == order ? PlaybackOrder.normal : order);
  }

  /// Sets the next thing to repeat, where the bar has the button.
  void cycleRepeat() {
    final shown = _shown;
    if (shown == null) return;
    final modes = _policy.kindOf(shown.item.kind).repeats;
    if (modes.isEmpty) return;
    _slot?.setRepeat(modes[(modes.indexOf(shown.repeat) + 1) % modes.length]);
  }

  /// Goes where the text leads: [addOpenListener] hears it.
  void open() {
    final shown = _shown;
    final destination = switch (shown?.opens) {
      PlayerBarOpens.item => PlayerBarDestination.item(shown!.item),
      PlayerBarOpens.player => PlayerBarDestination.player(shown!.item),
      PlayerBarOpens.nothing || null => null,
    };
    if (destination == null) return;
    _act(
      PlayerBarAction.open,
      () => _openListeners.tell((listener) => listener(destination)),
    );
  }

  bool _isAsking = false;

  /// Runs [act] on the shown item once the host allows it. While the host
  /// thinks, a press that it would be asked about too does nothing.
  void _act(PlayerBarAction action, VoidCallback act) {
    final item = _shownItem;
    final mayAct = _mayAct;
    if (item == null) return;
    if (mayAct == null || _isPreview || !_policy.asks.contains(action)) {
      return act();
    }
    if (_isAsking) return;
    final answer = mayAct(action, item);
    if (answer is bool) {
      if (answer) act();
      return;
    }
    _isAsking = true;
    unawaited(_actLater(answer, act));
  }

  Future<void> _actLater(Future<bool> answer, VoidCallback act) async {
    var isAllowed = false;
    try {
      isAllowed = await answer;
    } finally {
      _isAsking = false;
    }
    if (isAllowed && !_isDisposed) act();
  }

  /// A press on the speed button.
  @override
  void tapSpeed() {
    if (_speed.tap()) _hintHold();
  }

  /// The speed button is held.
  @override
  void holdSpeed() => _speed.gesture(PlayerBarMenuGesture.hold);

  /// A pointer rests on the speed button.
  @override
  void hoverSpeed() => _speed.gesture(PlayerBarMenuGesture.hover);

  /// A step of the speed menu was pressed.
  @override
  void pickSpeed(double speed) => _speed.pick(speed);

  /// The menu's slider was dragged to [speed].
  @override
  void slideSpeed(double speed) => _speed.slide(speed);

  /// The menu's slider was let go.
  @override
  void endSpeedSlide() => _speed.endSlide();

  /// The speed menu closed.
  @override
  void closeSpeedMenu() => _speed.closeMenu();

  Duration? _lastSpeedTap;
  bool _hasHinted = false;

  void _hintHold() {
    final rule = _policy.speed.hint;
    final (now, last) = (_clock(), _lastSpeedTap);
    _lastSpeedTap = now;
    if (rule == null) return;
    var PlayerBarHintRecord(:taps, :shown) = _readHint?.call() ?? _ownHint;
    taps++;
    final isDue =
        !_hasHinted &&
        taps >= rule.fromTap &&
        shown < rule.most &&
        (last == null ||
            rule.quietFor == Duration.zero ||
            now - last > rule.quietFor) &&
        _random() < rule.chance;
    if (isDue) shown++;
    final hint = _ownHint = PlayerBarHintRecord(taps: taps, shown: shown);
    _onHint?.call(hint);
    if (!isDue) return;
    _hasHinted = true;
    _noticeListeners.tell(
      (listener) => listener(const PlayerBarNotice.holdForSpeeds()),
    );
  }

  /// The slot whose position the user holds, or null.
  PlaybackSlot? _held;
  Duration? _seekPosition;

  /// The user takes hold of the line: nothing is heard until [endSeek] or
  /// [cancelSeek]. Another item ends it too.
  @override
  void beginSeek() {
    final shown = _shown;
    if (_held != null ||
        shown?.progress != PlayerBarProgress.seeks ||
        shown?.duration == null) {
      return;
    }
    _held = _slot?..holdPosition(pauses: true);
  }

  /// The held line is at [position].
  @override
  void seekTo(Duration position) {
    final (held, duration) = (_held, _shown?.duration);
    if (held == null || duration == null) return;
    final last = duration - _policy.seek.endGap;
    final to = position > last ? last : position;
    _seekPosition = to < Duration.zero ? Duration.zero : to;
    if (_policy.seek.isLive) held.seekTo(_seekPosition!);
    _refresh();
  }

  /// The line is let go: the item goes on from there.
  @override
  void endSeek() {
    final (held, to) = (_held, _seekPosition);
    if (held == null) return;
    if (to != null && !_policy.seek.isLive) held.seekTo(to);
    _letGo(plays: _policy.seek.playsAfter);
  }

  /// The gesture was given up: the item goes on as before.
  @override
  void cancelSeek() => _letGo();

  void _letGo({bool plays = false}) {
    final held = _held;
    if (held == null) return;
    _held = null;
    _seekPosition = null;
    held.releasePosition(plays: plays);
    _refresh();
  }

  Timer? _resting;

  /// A pointer came over the text, or left it.
  void hoverText({required bool isOver}) {
    _resting?.cancel();
    final shown = _shown;
    if (!isOver || shown == null) return;
    final wait = _policy.kindOf(shown.item.kind).hoverOpens;
    if (wait == null) return;
    _resting = Timer(wait, () {
      final item = _shownItem;
      if (item == null) return;
      if (_policy.kindOf(item.kind).hoverOpens == null) return;
      _openListeners.tell(
        (listener) => listener(PlayerBarDestination.player(item)),
      );
    });
  }

  /// The app's own volume.
  ValueListenable<PlaybackVolume> get volume => _player.volume;

  /// How loud the shown item may be set: 1 is as it was recorded.
  double get loudest => switch (_shownItem) {
    final item? => _player.policy.volume.loudestOf(item.kind),
    null => 1,
  };

  bool get _hasVolume =>
      _shown?.controls.contains(PlayerBarControl.volume) ?? false;

  /// Sets the volume, where the bar has it.
  void setVolume(double level) {
    if (_hasVolume) _player.setVolume(level);
  }

  /// Mutes the player or lets it be heard again, where the bar has a volume.
  void setMuted({required bool isMuted}) {
    if (_hasVolume) _player.setMuted(muted: isMuted);
  }

  /// The slot in front. While one empties, the player may still name it: the
  /// other one is taken at once, so the bar does not blink.
  PlaybackSlot? _inFront() => [
    ?_preview,
    ?_player.foremost.value,
    _player.voice,
    _player.music,
  ].where((slot) => slot.state.value is PlaybackSlotState$Holding).firstOrNull;

  void _refresh() {
    if (_isDisposed) return;
    final slot = _isSuppressed ? null : _inFront();
    final held = slot?.state.value;
    if (slot == null ||
        held is! PlaybackSlotState$Holding ||
        !(_filter?.call(held.item) ?? true)) {
      _slot = null;
      _follow(null);
      _waitLoading(null);
      _$state.value = const PlayerBarState.hidden();
      return;
    }
    _slot = slot;
    if (held.item != _shownItem) {
      _follow(held.item);
      // The slot may have moved on meanwhile.
      return _refresh();
    }
    _waitLoading(held is PlaybackSlotState$Loading ? held.item : null);
    _$state.value = _stateOf(slot, held);
    if (held.position == _movedTo) return;
    _movedTo = held.position;
    _moveListeners.tell((listener) => listener());
  }

  /// Where the shown item was moved last.
  Duration? _movedTo;

  void _follow(PlaybackItem? item) {
    _shownItem = item;
    _speed.drop();
    _facts?.removeListener(_refresh);
    _facts = switch (item) {
      final _? when _isPreview => const StillValue(PlayerBarFacts(isOwn: true)),
      final item? => _factsOf(item)..addListener(_refresh),
      null => null,
    };
    // The last step: it tells the state, and the slot may too.
    _letGo();
  }

  PlaybackItem? _loadingItem;
  Timer? _loadingWait;
  bool _saysLoading = false;

  void _waitLoading(PlaybackItem? item) {
    if (item == _loadingItem) return;
    _loadingItem = item;
    _loadingWait?.cancel();
    if (item == null) {
      _saysLoading = false;
      return;
    }
    final wait = _policy.loadingAfter;
    _saysLoading = wait == Duration.zero;
    if (wait == null || _saysLoading) return;
    _loadingWait = Timer(wait, () {
      _saysLoading = true;
      _refresh();
    });
  }

  PlayerBarState _stateOf(PlaybackSlot slot, PlaybackSlotState$Holding held) {
    final item = held.item;
    final facts = _facts?.value ?? const PlayerBarFacts();
    final rule = _policy.kindOf(item.kind);
    final duration = held.duration ?? item.duration;
    return PlayerBarState.shown(
      slot: slot.kind,
      item: item,
      phase: switch (held) {
        PlaybackSlotState$Paused() => PlayerBarPhase.paused,
        PlaybackSlotState$Failed() => PlayerBarPhase.failed,
        PlaybackSlotState$Loading() when _saysLoading => PlayerBarPhase.loading,
        _ => PlayerBarPhase.playing,
      },
      problem: switch (held) {
        PlaybackSlotState$Failed(:final problem) => problem,
        _ => null,
      },
      text: rule.text.textOf(item.kind, facts),
      controls: _isPreview ? const {} : _controlsOf(rule, held, duration),
      canSwipe: rule.steps == PlayerBarSteps.swipe && !_isPreview,
      hasPrevious: held.hasPrevious,
      hasNext: held.hasNext,
      progress: rule.progress,
      duration: duration,
      seekPosition: _seekPosition,
      speed: held.speed,
      menuSpeed: _speed.waiting,
      order: held.order,
      repeat: held.repeat,
      opens: switch (facts) {
        // It is in the chat the user looks at.
        _ when _isPreview => PlayerBarOpens.nothing,
        PlayerBarFacts(isElsewhere: true) => rule.opensElsewhere,
        _ => rule.opens,
      },
    );
  }

  static Set<PlayerBarControl> _controlsOf(
    PlayerBarKindRule rule,
    PlaybackSlotState$Holding held,
    Duration? duration,
  ) {
    final hasSteps = switch (rule.steps) {
      PlayerBarSteps.none || PlayerBarSteps.swipe => false,
      PlayerBarSteps.buttons => true,
      PlayerBarSteps.buttonsWhenLeading => held.hasPrevious || held.hasNext,
    };
    final hasSpeed = switch (rule.speedFrom) {
      null => false,
      Duration.zero => true,
      final least => duration != null && duration >= least,
    };
    return {
      if (hasSteps) ...[PlayerBarControl.previous, PlayerBarControl.next],
      if (hasSpeed) PlayerBarControl.speed,
      if (rule.orders.isNotEmpty) PlayerBarControl.order,
      if (rule.repeats.isNotEmpty) PlayerBarControl.repeat,
      if (rule.hasVolume) PlayerBarControl.volume,
    };
  }

  /// Lets go of the player; what plays goes on.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _follow(null);
    _waitLoading(null);
    _resting?.cancel();
    _slot = null;
    _preview?.state.removeListener(_refresh);
    for (final source in _sources) {
      source.removeListener(_refresh);
    }
    _openListeners.close();
    _noticeListeners.close();
    _speedMenuListeners.close();
    _moveListeners.close();
    _$state.dispose();
  }
}
