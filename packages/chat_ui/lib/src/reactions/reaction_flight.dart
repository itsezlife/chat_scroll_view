import 'dart:math' as math;

import 'package:chat_ui/src/reactions/reaction_flight_policy.dart';
import 'package:chat_ui/src/reactions/reaction_people_throw.dart';
import 'package:chat_ui/src/reactions/reaction_swarm.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// What a **reaction flight** asks of the chip it goes to.
///
/// A new chip of the user's leaves its picture out while it is [flying]: the
/// picture on its way is that picture. What else waits for the landing is
/// the chip's family's.
@immutable
final class ReactionLanding {
  /// A picture on its way, [progress] of it behind.
  const ReactionLanding.flying(this.progress) : flying = true;

  const ReactionLanding._landed() : flying = false, progress = 1;

  /// Nothing on its way: the chip draws all it has.
  static const ReactionLanding none = ReactionLanding._landed();

  /// Whether a picture is on its way to the chip.
  final bool flying;

  /// How much of the way is behind it.
  final double progress;

  @override
  bool operator ==(Object other) =>
      other is ReactionLanding &&
      other.flying == flying &&
      other.progress == progress;

  @override
  int get hashCode => Object.hash(flying, progress);
}

/// The chip of [reaction] under [message] as a flight's landing place: it
/// says where its picture is, and hears what to leave out.
final class ReactionFlightTarget extends ChangeNotifier
    implements ValueListenable<ReactionLanding> {
  /// A chip whose picture is at [picture] on the screen now; null while it
  /// is not laid out.
  ReactionFlightTarget({
    required this.message,
    required this.reaction,
    required this.picture,
    required this.mine,
  });

  /// The message's id.
  final int message;

  /// The chip's reaction.
  final Reaction reaction;

  /// Where the chip's picture is, in the screen's coordinates.
  final Rect? Function() picture;

  /// Whether the user has chosen the reaction. A run to a chip that was the
  /// user's and is not any more (a choice taken back or refused) ends.
  bool mine;

  ReactionLanding _landing = ReactionLanding.none;

  @override
  ReactionLanding get value => _landing;

  bool _activates = false;

  /// Whether the reaction was chosen since this was last asked: true once,
  /// as a run lands here or plays in place. The chip's picture then plays
  /// what the reaction does (`ReactionRole.activate`).
  bool takeActivation() {
    final activates = _activates;
    _activates = false;
    return activates;
  }

  void _activate() {
    _activates = true;
    notifyListeners();
  }

  void _land(ReactionLanding landing) {
    if (landing == _landing) return;
    _landing = landing;
    notifyListeners();
  }
}

/// The effect of a run at one moment.
@immutable
final class ReactionFlightEffect {
  const ReactionFlightEffect._({required this.box, required this.elapsed});

  /// Its box, centred on the chip's picture.
  final Rect box;

  /// How long it has played.
  final Duration elapsed;
}

/// One run of a [ReactionFlight]: a picture on its way to a chip, then the
/// effect around it; or the effect alone, without an [origin].
final class ReactionFlightRun {
  ReactionFlightRun._({
    required this.message,
    required this.reaction,
    required this.origin,
    required this.policy,
    required this.content,
    required this.swarm,
    required this.people,
    required math.Random random,
  }) {
    thrown = people.isEmpty
        ? null
        : ReactionPeopleThrow(
            count: people.length,
            extent: policy.effectExtent,
            lasts: _effectLasts,
            random: random,
          );
  }

  /// The message's id.
  final int message;

  /// The reaction chosen.
  final Reaction reaction;

  /// Where the picture starts, in the screen's coordinates; null plays the
  /// effect in place.
  final Rect? origin;

  /// The family's rules, as they were at the start.
  final ReactionFlightPolicy policy;

  /// The effect's content; null for a reaction that has none.
  final ContentKey? content;

  /// The effect of a reaction without [content] for one, null with it.
  final ReactionSwarm? swarm;

  /// Whose pictures are thrown beside the effect.
  final List<UserId> people;

  /// How they are; null for nobody.
  late final ReactionPeopleThrow? thrown;

  Duration get _effectLasts =>
      swarm?.duration ?? ReactionFlightPolicy.effectCap;

  ReactionFlightTarget? _target;
  Rect? _lastPicture;
  bool _wasMine = false;
  bool _activated = false;
  Duration? _startedAt;
  Duration? _movedAt;
  Duration? _effectAt;
  Duration? _fadedAt;
  Duration _now = Duration.zero;

  double get _progress => switch (_movedAt) {
    final at? =>
      ((_now - at).inMicroseconds / policy.move.inMicroseconds).clamp(0.0, 1.0),
    null => 0,
  };

  bool get _lands => origin != null && _progress < 1 && _fadedAt == null;

  // The chip's picture now, or where it last was.
  Rect? get _place => _lastPicture = _target?.picture() ?? _lastPicture;

  /// Where the picture on its way is; null before it leaves and once it has
  /// landed. Follows the chip: read it after the layout of a frame.
  Rect? get picture => switch ((origin, _movedAt, _place)) {
    (final from?, _?, final to?) when _progress < 1 => policy.pictureAt(
      from,
      to,
      _progress,
    ),
    _ => null,
  };

  /// The effect; null before it starts. Follows the chip as [picture] does.
  ReactionFlightEffect? get effect => switch ((_effectAt, _place)) {
    (final at?, final place?) => ReactionFlightEffect._(
      box: Rect.fromCenter(
        center: place.center,
        width: policy.effectExtent,
        height: policy.effectExtent,
      ),
      elapsed: _now - at,
    ),
    _ => null,
  };

  /// How much of the run shows: less than 1 once it gives way.
  double get opacity => switch (_fadedAt) {
    final at? =>
      1 -
          ((_now - at).inMicroseconds / math.max(1, policy.fade.inMicroseconds))
              .clamp(0.0, 1.0),
    null => 1,
  };
}

/// The **reaction flight** of one chat: the chosen picture goes from where
/// it was chosen to its chip, and an effect plays around the chip.
///
/// The host joins the parts: it calls [start] beside setting the reaction,
/// with the rectangle the picture was chosen at, or without one to play the
/// effect in place. The chips' rows register their chips ([attach]) and
/// leave out what the run draws; a `ReactionFlightOverlay` draws the [runs].
///
/// A run follows its chip while the chat scrolls. It waits a moment for a
/// chip that is not there yet, and ends when its chip goes. On a phone a new
/// run fades the chat's last one out; on a desktop each chip has its own
/// ([ReactionFlightPolicy]). With motion off ([configure]) nothing runs, and
/// nothing is ever left out of a chip.
final class ReactionFlight extends ChangeNotifier {
  /// A chat's flight. [onEffect] is called as an effect starts, at most once
  /// in [effectGuard]: a phone's tick under the finger. [random] throws the
  /// swarm.
  ReactionFlight({required this.set, this.onEffect, math.Random? random})
    : _random = random ?? math.Random();

  /// How long after an effect's start another does not call [onEffect].
  static const Duration effectGuard = Duration(milliseconds: 200);

  /// What the reactions are drawn with.
  final ReactionSet set;

  /// Called as an effect starts.
  final VoidCallback? onEffect;

  final math.Random _random;

  ReactionFlightPolicy _policy = const ReactionFlightPolicy.mobile();
  bool _animates = true;
  Duration? _feltAt;

  late final Ticker _ticker = Ticker(_onTick, debugLabel: 'ReactionFlight');
  final Map<(int, Reaction), ReactionFlightTarget> _targets = {};
  final ValueNotifier<List<ReactionFlightRun>> _runs = ValueNotifier(const []);

  /// The runs now, the newest last. It changes as runs start and end; the
  /// flight itself notifies on every frame of them.
  ValueListenable<List<ReactionFlightRun>> get runs => _runs;

  /// Whether a picture chosen as [reaction] is out of its place, on its way.
  bool isOut(Reaction reaction) => _runs.value.any(
    (run) => run.reaction == reaction && run._movedAt != null && run._lands,
  );

  /// Sets the family's rules, and whether anything moves at all. Without
  /// motion what runs is dropped.
  void configure({
    required ReactionFlightPolicy policy,
    required bool animates,
  }) {
    _policy = policy;
    _animates = animates;
    if (!animates) clear();
  }

  /// Sends [reaction] to its chip under [message] from [origin], the
  /// picture's rectangle on the screen; without one the effect plays in
  /// place, with the pictures of [people] thrown out where the family does
  /// so ([ReactionFlightPolicy.throwsPeople]). Call it for a reaction that was
  /// added, not for one taken away.
  void start(
    int message,
    Reaction reaction, {
    Rect? origin,
    List<UserId> people = const [],
  }) {
    if (!_animates) return;
    final policy = _policy;
    for (final run in _runs.value) {
      if (policy.onePerChat ||
          (run.message == message && run.reaction == reaction)) {
        _giveWay(run);
      }
    }
    final content = set.contentOf(reaction, ReactionRole.around);
    final run = ReactionFlightRun._(
      message: message,
      reaction: reaction,
      origin: origin,
      policy: policy,
      content: content,
      swarm: content == null
          ? ReactionSwarm.of(
              policy,
              _random,
              custom: switch (reaction) {
                Reaction$Custom() => true,
                Reaction$Emoji() => false,
              },
              lead: origin == null ? policy.placeLead : Duration.zero,
            )
          : null,
      people: policy.throwsPeople ? List.unmodifiable(people) : const [],
      random: _random,
    );
    _meet(run, _targets[(message, reaction)]);
    _show([
      // One that has no fade is over.
      for (final run in _runs.value)
        if (run._fadedAt == null || run.policy.fade > Duration.zero) run,
      run,
    ]);
    if (!_ticker.isActive) _ticker.start();
  }

  /// Ends the runs under [message], as a new run would.
  void cancel(int message) =>
      _cancel(_runs.value.where((run) => run.message == message));

  /// Ends every run, as a new one would: a message was sent.
  void cancelAll() => _cancel(_runs.value);

  /// Drops every run at once: the chat is left.
  void clear() {
    _runs.value.forEach(_release);
    _show(const []);
  }

  /// Takes [target] as the place its reaction's runs land at.
  void attach(ReactionFlightTarget target) {
    final key = (target.message, target.reaction);
    _targets[key] = target;
    for (final run in _runs.value) {
      if ((run.message, run.reaction) == key && run._fadedAt == null) {
        _meet(run, target);
      }
    }
  }

  /// Lets [target] go; its runs end unless its row is made again within the
  /// frame.
  void detach(ReactionFlightTarget target) {
    final key = (target.message, target.reaction);
    if (identical(_targets[key], target)) _targets.remove(key);
    for (final run in _runs.value) {
      // It keeps where the chip was: a run that fades goes on there.
      if (identical(run._target, target)) run._target = null;
    }
  }

  @override
  void dispose() {
    // Told to nobody: the chat's rows go with it.
    _ticker.dispose();
    _runs.dispose();
    super.dispose();
  }

  void _meet(ReactionFlightRun run, ReactionFlightTarget? target) {
    if (target == null) return;
    run
      .._target = target
      .._wasMine = target.mine;
    if (run._lands) target._land(ReactionLanding.flying(run._progress));
  }

  void _release(ReactionFlightRun run) =>
      run._target?._land(ReactionLanding.none);

  void _giveWay(ReactionFlightRun run) {
    if (run._fadedAt != null) return;
    run._place;
    run._fadedAt = run._now;
    _release(run);
  }

  void _cancel(Iterable<ReactionFlightRun> runs) {
    runs.forEach(_giveWay);
    _show([
      for (final run in _runs.value)
        if (run._fadedAt == null || run.policy.fade > Duration.zero) run,
    ]);
  }

  void _show(List<ReactionFlightRun> runs) {
    if (runs.isEmpty) _ticker.stop();
    if (!listEquals(runs, _runs.value)) _runs.value = List.unmodifiable(runs);
  }

  void _onTick(Duration _) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    _show([
      for (final run in _runs.value)
        if (_advance(run, now)) run else ?_dropped(run),
    ]);
    notifyListeners();
  }

  ReactionFlightRun? _dropped(ReactionFlightRun run) {
    _release(run);
    return null;
  }

  // Whether [run] goes on.
  bool _advance(ReactionFlightRun run, Duration now) {
    final started = run._startedAt ??= now;
    // A run that gave way before its first frame counts from it.
    if (run._now == Duration.zero && run._fadedAt != null) run._fadedAt = now;
    run._now = now;
    if (run._fadedAt case final at?) return now - at < run.policy.fade;

    final policy = run.policy;
    final target = run._target;
    if (target == null) {
      return run._lastPicture == null && now - started < _patience;
    }
    if (target.mine) {
      run._wasMine = true;
    } else if (run._wasMine) {
      return false;
    }
    if (run.origin != null) {
      if (now - started < policy.lead) return true;
      run._movedAt ??= now;
    }
    if (run._effectAt == null &&
        (run.origin == null || run._progress >= policy.effectFrom)) {
      run._effectAt = now;
      _feel(now);
    }
    target._land(
      run._lands ? ReactionLanding.flying(run._progress) : ReactionLanding.none,
    );
    // With the effect in place; as the picture lands, when one flew.
    if (!run._activated && run._effectAt != null && !run._lands) {
      run._activated = true;
      target._activate();
    }
    run._place;
    return switch (run._effectAt) {
      final at? => now - at < run._effectLasts || run._lands,
      null => true,
    };
  }

  static const Duration _patience = ReactionFlightPolicy.patience;

  void _feel(Duration now) {
    if (_feltAt case final at? when now - at < effectGuard) return;
    _feltAt = now;
    onEffect?.call();
  }
}
