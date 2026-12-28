import 'dart:async';

import 'package:chat_ui/src/full_player/full_player_policy.dart';
import 'package:chat_ui/src/full_player/full_player_seams.dart';
import 'package:chat_ui/src/full_player/full_player_state.dart';
import 'package:chat_ui/src/listeners/controller_listeners.dart';
import 'package:chat_ui/src/player/player_bar_controller.dart';
import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/player_controls.dart';
import 'package:chat_ui/src/player/player_speed_button.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_player/mpx_player.dart';

/// The full player for music, with no widget: the shared player's music slot
/// in, one [FullPlayerState] out, and what the user does on it. A sheet and a
/// panel draw the same one ([FullPlayerPolicy.form] chooses).
///
/// ```dart
/// final full = FullPlayerController(
///   player: player,
///   policy: FullPlayerPolicy.of(platform),
///   factsOf: messages.playerFactsOf,
///   gates: {
///     FullPlayerAction.forward: rights.mayForward,
///     FullPlayerAction.showInChat: messages.exists,
///   },
///   onAction: (action, item) => router.actOn(action, item),
/// );
/// ```
///
/// ## What the user does
///
/// | Call | Effect |
/// | --- | --- |
/// | [toggle] | pauses, plays, or tries a failed track again |
/// | [next], [previous] | go there, where the queue leads somewhere |
/// | [pressStep], [releaseStep], [cancelStep] | the same by a press, which scans once it is held |
/// | [chooseOrder], [chooseRepeat], [cycleOrder], [cycleRepeat] | one of those the queue's rules offer |
/// | [tapSpeed] to [closeSpeedMenu] | as on the player bar |
/// | [beginSeek], [seekTo], [endSeek], [cancelSeek] | the line; the track is moved as it is let go |
/// | [play] | a row of the list |
/// | [showRows], [retry], [search] | which part of the list is in view, and what of it is shown |
/// | [act], [chooseCast] | asks the host |
///
/// While it is closed every call does nothing. While one button scans, or the
/// line is held, the others do nothing.
///
/// ## The list
///
/// It is the queue's own window ([FullPlayerWindow]). The surface tells the
/// rows in view, and the queue loads on while one of them is near an end. A
/// search filters what is loaded and loads on by the same rule, up to
/// [FullPlayerSearchRule.upTo] items.
///
/// ## Listeners
///
/// [addListener] hears [value] change; a position that moves changes nothing,
/// so a line reads [position] while painting. [addNoticeListener] hears what
/// to tell the user, on the surface the player is on, [addSpeedMenuListener]
/// that the speed menu opens, and [addCloseListener] that a pointer left the
/// panel for good. A listener added twice hears once. After [dispose] every
/// call is a silent no-op.
final class FullPlayerController
    implements ValueListenable<FullPlayerState>, PlayerControls {
  /// The full player over the music of [player].
  ///
  /// [factsOf] looks up what the host knows of a track. An action shows while
  /// its gate in [gates] is open, and never without one; [onAction] does it.
  /// [cast] is the host's way to other devices, null where it has none.
  /// [windowOf] finds the list of a queue, for a host with a queue of its own.
  FullPlayerController({
    required SharedPlayer player,
    required FullPlayerPolicy policy,
    required PlayerBarFactsOf factsOf,
    Map<FullPlayerAction, FullPlayerGate> gates = const {},
    FullPlayerActionHandler? onAction,
    PlayerCast? cast,
    FullPlayerWindowOf windowOf = FullPlayerWindow.of,
  }) : _player = player,
       _policy = policy,
       _factsOf = factsOf,
       _gates = gates,
       _onAction = onAction,
       _cast = cast,
       _windowOf = windowOf {
    _speed = PlayerSpeedButton(
      rule: () => _policy.speed,
      read: () => switch (_open) {
        final open? when open.controls.contains(FullPlayerControl.speed) =>
          open.speed,
        _ => null,
      },
      write: _slot.setSpeed,
      onNotice: (notice) =>
          _noticeListeners.tell((listener) => listener(notice)),
      onMenu: () => _speedMenuListeners.tell((listener) => listener()),
      onChanged: _refresh,
      readOther: () => _slot.otherSpeed,
    );
    for (final source in _sources) {
      source.addListener(_refresh);
    }
    _slot.queue.addListener(_followQueue);
    _followQueue();
  }

  final SharedPlayer _player;
  final PlayerBarFactsOf _factsOf;
  final Map<FullPlayerAction, FullPlayerGate> _gates;
  final FullPlayerActionHandler? _onAction;
  final PlayerCast? _cast;
  final FullPlayerWindowOf _windowOf;
  late final PlayerSpeedButton _speed;

  final ControllerValue<FullPlayerState> _$state = ControllerValue(
    const FullPlayerState.closed(),
  );
  final ControllerListeners<ValueChanged<PlayerBarNotice>> _noticeListeners =
      ControllerListeners();
  final ControllerListeners<VoidCallback> _speedMenuListeners =
      ControllerListeners();
  final ControllerListeners<VoidCallback> _moveListeners =
      ControllerListeners();
  final ControllerListeners<VoidCallback> _closeListeners =
      ControllerListeners();

  PlaybackSlot get _slot => _player.music;

  List<Listenable> get _sources => [
    _slot.state,
    _player.voice.state,
    ?_cast?.state,
  ];

  @override
  FullPlayerState get value => _$state.value;

  FullPlayerState$Open? get _open => switch (value) {
    final FullPlayerState$Open open when !_isDisposed => open,
    _ => null,
  };

  @override
  PlayerReading? get reading => _open;

  @override
  PlayerBarSpeedRule? get speedRule => _policy.speed;

  /// Whether [dispose] was called.
  bool get isDisposed => _isDisposed;
  bool _isDisposed = false;

  /// Where the track is now, or where the user holds it; read while painting.
  @override
  Duration get position => _seekPosition ?? _slot.position;

  /// The rules; another one takes effect at once.
  FullPlayerPolicy get policy => _policy;
  FullPlayerPolicy _policy;
  set policy(FullPlayerPolicy value) {
    if (_isDisposed || identical(value, _policy)) return;
    _policy = value;
    if (_item case final item?) _follow(item);
    _listTracks();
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

  /// Hears what to tell the user: a new speed.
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

  /// Hears that the panel is to close, as the pointer is gone from it.
  void addCloseListener(VoidCallback listener) => _closeListeners.add(listener);

  /// Stops [listener] from hearing it.
  void removeCloseListener(VoidCallback listener) =>
      _closeListeners.remove(listener);

  // --- The track ---

  /// Pauses what plays or loads, plays what is paused, tries again what
  /// failed.
  void toggle() {
    if (_open == null) return;
    _slot.state.value.isOn ? _slot.pause() : _slot.play();
  }

  bool get _isBusy => isScanning || _isHeld;

  /// Goes to the next track.
  void next() {
    if (_canStep(isForward: true)) _slot.next();
  }

  /// Goes to the previous track, or to the start of this one, by the queue's
  /// rules.
  void previous() {
    if (_canStep(isForward: false)) _slot.previous();
  }

  bool _canStep({required bool isForward}) {
    final open = _open;
    if (open == null || !_policy.hasSteps || _isBusy) return false;
    return isForward ? open.hasNext : open.hasPrevious;
  }

  PlaybackScan? _scan;

  /// The step button that is down: forward, back, or null for none.
  bool? _pressed;

  /// Whether a held button runs through the track.
  bool get isScanning => _scan?.hasStarted ?? false;

  /// The button to the next track is down, or the one to the previous. Held on
  /// it scans, by [PlaybackQueueRules.scan].
  void pressStep({required bool isForward}) {
    if (_open == null || !_policy.hasSteps) return;
    if (_pressed != null || _isHeld) return;
    _pressed = isForward;
    if (_policy.queue.scan case final rule?) {
      _scan = PlaybackScan(_slot, rule, isForward: isForward);
    }
  }

  /// The button is let go: a step, unless it scanned.
  void releaseStep() {
    final isForward = _pressed;
    if (isForward == null) return;
    if (_endPress()) return;
    isForward ? next() : previous();
  }

  /// The press moved away from the button, or was taken from it: no step comes
  /// of it.
  void cancelStep() => _endPress();

  /// Ends the press; whether it scanned.
  bool _endPress() {
    final scan = _scan;
    _scan = null;
    _pressed = null;
    return scan?.end() ?? false;
  }

  /// Sets the order the queue is played in, one of its rules'.
  void chooseOrder(PlaybackOrder order) {
    final open = _open;
    if (open == null || !_policy.queue.orders.contains(order)) return;
    final isOff = _policy.resetsWhenChosenAgain && open.order == order;
    _slot.setOrder(isOff ? PlaybackOrder.normal : order);
  }

  /// Sets what repeats, one of the queue's rules'.
  void chooseRepeat(PlaybackRepeat repeat) {
    final open = _open;
    if (open == null || !_policy.queue.repeats.contains(repeat)) return;
    final isOff = _policy.resetsWhenChosenAgain && open.repeat == repeat;
    _slot.setRepeat(isOff ? PlaybackRepeat.off : repeat);
  }

  /// Goes on to the next order offered.
  void cycleOrder() {
    final open = _open;
    if (open == null) return;
    _slot.setOrder(_after(_policy.queue.orders, open.order));
  }

  /// Goes on to the next repeat offered.
  void cycleRepeat() {
    final open = _open;
    if (open == null) return;
    _slot.setRepeat(_after(_policy.queue.repeats, open.repeat));
  }

  static T _after<T>(List<T> offered, T now) =>
      offered[(offered.indexOf(now) + 1) % offered.length];

  /// A press on the speed button.
  @override
  void tapSpeed() => _speed.tap();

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

  bool _isHeld = false;
  Duration? _seekPosition;

  /// The user takes hold of the line.
  @override
  void beginSeek() {
    final rule = _policy.seek;
    if (rule == null || _isBusy) return;
    if (!(_open?.controls.contains(FullPlayerControl.seek) ?? false)) return;
    cancelStep();
    _isHeld = true;
    _slot.holdPosition(pauses: rule.isSilent);
  }

  /// The held line is at [position]; the track is not moved yet.
  @override
  void seekTo(Duration position) {
    final duration = _open?.duration;
    if (!_isHeld || duration == null) return;
    final last = duration - (_policy.seek?.endGap ?? Duration.zero);
    final to = position > last ? last : position;
    _seekPosition = to.isNegative ? Duration.zero : to;
    _refresh();
  }

  /// The line is let go: the track goes on from there.
  @override
  void endSeek() {
    if (!_isHeld) return;
    if (_seekPosition case final to?) _slot.seekTo(to);
    cancelSeek();
  }

  /// The gesture was given up: the track goes on as before.
  @override
  void cancelSeek() {
    if (!_isHeld) return;
    _isHeld = false;
    _seekPosition = null;
    _slot.releasePosition();
    _refresh();
  }

  // --- The list ---

  PlaybackQueue? _queue;
  FullPlayerWindow? _window;

  /// The rows shown, made anew only when one of them is another.
  List<PlaybackItem> _rows = const [];

  /// The first and the last row in view.
  (PlaybackItemKey, PlaybackItemKey)? _viewed;
  String _query = '';
  Timer? _typing;

  void _followQueue() {
    _queue?.removeListener(_changeList);
    _queue = _slot.queue.value?..addListener(_changeList);
    _window = switch (_queue) {
      final queue? => _windowOf(queue),
      null => null,
    };
    _viewed = null;
    _changeList();
  }

  void _changeList() {
    _listTracks();
    _refresh();
    _loadOn();
  }

  /// The rules of the search that is on, or null.
  FullPlayerSearchRule? get _searching =>
      _query.isEmpty ? null : _policy.list?.search;

  /// Whether the top row is the oldest.
  bool get _isTurned {
    final rule = _policy.list;
    if (rule == null || !(_window?.isByTime ?? false)) return true;
    final isReversed = _slot.state.value.order == PlaybackOrder.reversed;
    return rule.isNewestFirst == (rule.turnsWithOrder && isReversed);
  }

  bool _wasTurned = true;

  void _listTracks() {
    _wasTurned = _isTurned;
    final items = _window?.items ?? const <PlaybackItem>[];
    final search = _searching;
    final rows = [
      for (final item in _wasTurned ? items : items.reversed)
        if (search == null ||
            search.match.matches(
              _query,
              _factsOf(item).value ?? const PlayerBarFacts(),
            ))
          item,
    ];
    final isSame =
        rows.length == _rows.length &&
        rows.indexed.every((row) => identical(row.$2, _rows[row.$1]));
    if (!isSame) _rows = rows;
  }

  PlaybackEnd get _top => _wasTurned ? PlaybackEnd.oldest : PlaybackEnd.newest;

  PlaybackSide _sideOf(PlaybackEnd end) {
    final window = _window;
    if (window == null) return PlaybackSide.end;
    final side = window.sideOf(end);
    // A search that has enough is at its end.
    final search = _searching;
    return search != null &&
            side == PlaybackSide.open &&
            window.items.length >= search.upTo
        ? PlaybackSide.end
        : side;
  }

  FullPlayerList? _listOf(PlayerBarFacts facts) {
    final rule = _policy.list;
    final window = _window;
    if (rule == null ||
        window == null ||
        window.items.length < rule.leastItems ||
        (facts.isElsewhere && !rule.listsElsewhere)) {
      return null;
    }
    return FullPlayerList(
      _rows,
      above: _sideOf(_top),
      below: _sideOf(_top.opposite),
      query: _searching == null ? '' : _query,
    );
  }

  /// The rows from [first] to [last] are in view: an end near them loads on.
  /// The surface tells it after every layout and scroll.
  void showRows(int first, int last) {
    if (_open?.list == null || _rows.isEmpty) return;
    int row(int at) => at.clamp(0, _rows.length - 1);
    _viewed = (_rows[row(first)].key, _rows[row(last)].key);
    _loadOn();
  }

  /// Loads what is past the ends in view. Rows are told by their item: what
  /// comes above them moves them, and they are looked up again.
  void _loadOn() {
    final (rule, list) = (_policy.list, _open?.list);
    if (rule == null || list == null) return;
    var (first, last) = (0, -1);
    if (_rows.isNotEmpty) {
      final viewed = _viewed;
      if (viewed == null) return;
      first = _rows.indexWhere((item) => item.key == viewed.$1);
      last = _rows.indexWhere((item) => item.key == viewed.$2);
      if (first < 0 || last < 0) return;
    } else if (_searching == null) {
      return;
    }
    final near = [
      if (first < rule.pagesWithin && list.above == PlaybackSide.open) _top,
      if (last >= _rows.length - rule.pagesWithin &&
          list.below == PlaybackSide.open)
        _top.opposite,
    ];
    if (near.isEmpty) return;
    near.forEach(_window!.loadMore);
    _refresh();
  }

  /// Loads the ends again that failed.
  void retry() {
    final list = _open?.list;
    if (list == null) return;
    for (final (side, end) in [
      (list.above, _top),
      (list.below, _top.opposite),
    ]) {
      if (side == PlaybackSide.failed) _window!.loadMore(end);
    }
    _refresh();
  }

  /// The search field has [query]: the list is filtered once the user rests,
  /// and whole again at once when it is empty.
  void search(String query) {
    final rule = _policy.list?.search;
    if (rule == null || _isDisposed) return;
    _typing?.cancel();
    final text = query.trim();
    if (text.isEmpty) return _searchFor('');
    _typing = Timer(rule.after, () => _searchFor(text));
  }

  void _searchFor(String text) {
    if (text == _query) return;
    _query = text;
    _viewed = null;
    _changeList();
  }

  /// A row was pressed: [item] plays from the same queue, or pauses and goes
  /// on when it is the one that plays.
  void play(PlaybackItem item) {
    final open = _open;
    if (open == null) return;
    _wasPressed = true;
    if (open.item == item) return toggle();
    _player.play(item, queue: _slot.queue.value);
  }

  // --- What the host does ---

  bool _isActing = false;

  /// What the host knows of [item], a row of the list, as it changes.
  ValueListenable<PlayerBarFacts?> factsOf(PlaybackItem item) => _factsOf(item);

  /// What can be done with [item], a row of the list, now.
  Set<FullPlayerAction> actionsOf(PlaybackItem item) => {
    for (final action in _policy.actions)
      if (_gates[action]?.call(item).value ?? false) action,
  };

  /// Asks the host to do [action] with [item], or with what plays. While an
  /// earlier one is not done a press does nothing.
  void act(FullPlayerAction action, {PlaybackItem? item}) {
    final on = item ?? _open?.item;
    if (on == null || _open == null || _isActing) return;
    if (!actionsOf(on).contains(action)) return;
    _wasPressed = true;
    if (_onAction?.call(action, on) case final Future<void> done) {
      _isActing = true;
      unawaited(done.whenComplete(() => _isActing = false));
    }
  }

  /// Asks the host for the devices the track can sound on.
  void chooseCast() {
    final open = _open;
    if (open == null || open.cast is PlayerCastState$Unavailable) return;
    _cast?.choose(open.item);
  }

  // --- The panel ---

  Timer? _leaving;

  /// Whether something was pressed since the pointer last left.
  bool _wasPressed = false;

  /// A pointer came over the panel, or left it.
  void hoverPanel({required bool isOver}) {
    _leaving?.cancel();
    if (isOver || _isDisposed) return;
    final FullPlayerPanelRule(:leavesAfter, :leavesAfterAction) = _policy.panel;
    _leaving = Timer(_wasPressed ? leavesAfterAction : leavesAfter, () {
      _closeListeners.tell((listener) => listener());
    });
    _wasPressed = false;
  }

  // --- The state ---

  PlaybackItem? _item;

  /// What is known of the track, and the gates of its actions.
  ValueListenable<PlayerBarFacts?>? _facts;
  List<Listenable> _followed = const [];

  void _follow(PlaybackItem? item) {
    _item = item;
    for (final source in _followed) {
      source.removeListener(_refresh);
    }
    _facts = item == null ? null : _factsOf(item);
    _followed = [
      ?_facts,
      if (item != null)
        for (final action in _policy.actions) ?_gates[action]?.call(item),
    ];
    for (final source in _followed) {
      source.addListener(_refresh);
    }
    _speed.drop();
    if (_isHeld) cancelSeek();
  }

  void _refresh() {
    if (_isDisposed) return;
    final held = _slot.state.value;
    final isCovered =
        _policy.closesUnderVoice &&
        _player.voice.state.value is PlaybackSlotState$Holding;
    if (held is! PlaybackSlotState$Holding || isCovered) {
      if (_item != null) _follow(null);
      _endPress();
      _$state.value = const FullPlayerState.closed();
      return;
    }
    if (held.item != _item) _follow(held.item);
    if (_wasTurned != _isTurned) _listTracks();
    _$state.value = _stateOf(held);
    if (held.position == _movedTo) return;
    _movedTo = held.position;
    _moveListeners.tell((listener) => listener());
  }

  /// Where the track was moved last.
  Duration? _movedTo;

  FullPlayerState _stateOf(PlaybackSlotState$Holding held) {
    final item = held.item;
    final facts = _facts?.value ?? const PlayerBarFacts();
    final duration = held.duration ?? item.duration;
    final speedFrom = _policy.speedFrom;
    return FullPlayerState.open(
      item: item,
      phase: switch (held) {
        PlaybackSlotState$Loading() => PlayerBarPhase.loading,
        PlaybackSlotState$Playing() => PlayerBarPhase.playing,
        PlaybackSlotState$Paused() => PlayerBarPhase.paused,
        PlaybackSlotState$Failed() => PlayerBarPhase.failed,
      },
      problem: switch (held) {
        PlaybackSlotState$Failed(:final problem) => problem,
        _ => null,
      },
      text: _policy.text.textOf(item.kind, facts),
      controls: {
        if (_policy.hasSteps) ...[
          FullPlayerControl.previous,
          FullPlayerControl.next,
        ],
        if (_policy.queue.orders.length > 1) FullPlayerControl.order,
        if (_policy.hasRepeat && _policy.queue.repeats.length > 1)
          FullPlayerControl.repeat,
        if (_policy.speed != null &&
            speedFrom != null &&
            duration != null &&
            duration >= speedFrom)
          FullPlayerControl.speed,
        if (_policy.seek != null && duration != null) FullPlayerControl.seek,
      },
      hasPrevious: held.hasPrevious,
      hasNext: held.hasNext,
      duration: duration,
      seekPosition: _seekPosition,
      buffered: _policy.seek == null ? const [] : held.buffered,
      speed: held.speed,
      menuSpeed: _speed.waiting,
      order: held.order,
      repeat: held.repeat,
      actions: actionsOf(item),
      list: _listOf(facts),
      cast: _cast?.state.value ?? const PlayerCastState.unavailable(),
    );
  }

  /// Lets go of the player; what plays goes on.
  void dispose() {
    if (_isDisposed) return;
    cancelStep();
    if (_isHeld) cancelSeek();
    _isDisposed = true;
    _follow(null);
    _typing?.cancel();
    _leaving?.cancel();
    _queue?.removeListener(_changeList);
    _slot.queue.removeListener(_followQueue);
    for (final source in _sources) {
      source.removeListener(_refresh);
    }
    _noticeListeners.close();
    _speedMenuListeners.close();
    _moveListeners.close();
    _closeListeners.close();
    _$state.dispose();
  }
}
