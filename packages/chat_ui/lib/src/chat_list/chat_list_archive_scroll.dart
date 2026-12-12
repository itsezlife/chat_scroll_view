import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ArchivePullFeel, ArchivePullOutcome, ChatListArchivePull;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// What the chat list's scroll needs of its hidden archive row: whether the
/// row is in the list and hidden above its top, its height, and the pull
/// that reveals it. The list view owns one and feeds it; the physics and
/// the scroll position read it.
///
/// Coordinates: 0 is the archive row's top, [top] the list's top while the
/// row is hidden (its height).
final class ChatListArchiveScroll {
  /// The scroll of a list whose [hidden] says whether its archive row is in
  /// the list and hidden, [top] the row's height, [collapse] how far the
  /// host's header collapses with the rows; a pull that ends calls
  /// [onOutcome], each feel [onFeel], an offset the list's new size
  /// corrected [onCorrected].
  ChatListArchiveScroll({
    required this.pull,
    required this.hidden,
    required this.top,
    required this.onOutcome,
    required this.onFeel,
    required this.scale,
    this.collapse = _none,
    this.onCorrected = _ignore,
  });

  static double _none() => 0;
  static void _ignore(double from, double to) {}

  /// The pull's rule.
  final ChatListArchivePull pull;

  /// Whether the row is in the list and hidden (not shown).
  final bool Function() hidden;

  /// The row's height: the list's top while it is hidden.
  final double Function() top;

  /// Hears how a pull ended, outside layout.
  final void Function(ArchivePullOutcome outcome) onOutcome;

  /// Hears what the pull felt, outside layout.
  final void Function(ArchivePullFeel feel) onFeel;

  /// The motion speed's scale of a duration.
  final Duration Function(Duration duration) scale;

  /// How far the host's header collapses with the rows past the list's
  /// top: a fling toward the top over a hidden row stops that far under
  /// it, the header collapsed.
  final double Function() collapse;

  /// Hears, after the frame, that the list's new size moved its offset
  /// [from] [to] with no scroll (rows came or went): the listeners heard
  /// it too.
  final void Function(double from, double to) onCorrected;

  /// Whether the list runs to its top on its own (a scroll to the top):
  /// no fling stop holds it under the header's collapse.
  bool toTop = false;

  // The time a pull holds is the frames': the last frame's stamp, which a
  // test's clock drives too.
  Duration get _now => SchedulerBinding.instance.currentSystemFrameTimeStamp;

  /// Whether the finger is pulling the hidden row.
  bool tracking = false;

  /// Whether the finger moves the list: no fling stop holds a drag.
  bool dragging = false;

  /// Whether the list is settling after a pull.
  bool settling = false;

  /// Whether the last pull armed, for the cover.
  final ValueNotifier<bool> armed = ValueNotifier<bool>(false);

  /// Whether a released pull is revealing the row, for the cover.
  final ValueNotifier<bool> revealing = ValueNotifier<bool>(false);

  /// Where the list settles after the last release, while it settles.
  double? settleTo;

  double _$shift = 0;

  /// Moves the list by [pixels] at its next layout: the hidden row came or
  /// went, and the rows under it stay where they were.
  void shiftBy(double pixels) => _$shift += pixels;

  /// The shift asked and not yet made; taking it clears it.
  double takeShift() {
    final shift = _$shift;
    _$shift = 0;
    return shift;
  }

  /// The list stands at [pixels]: while the finger pulls, the pull moves;
  /// otherwise, over a hidden row, the pull's clock hears the drift.
  void moved(double pixels) {
    if (!tracking) {
      if (hidden()) pull.drift(top() - pixels);
      return;
    }
    final feel = pull.move(top() - pixels, top(), at: _now);
    armed.value = pull.armed;
    if (feel != null) _later(() => onFeel(feel));
  }

  /// The finger lifted: the pull's outcome.
  ArchivePullOutcome release() {
    tracking = false;
    final wasArmed = pull.armed;
    final outcome = pull.release(at: _now);
    final reveal = outcome == ArchivePullOutcome.reveal;
    revealing.value = reveal;
    armed.value = reveal;
    // An armed release not felt yet is felt now.
    if (reveal && !wasArmed) _later(() => onFeel(ArchivePullFeel.armed));
    _later(() => onOutcome(outcome));
    return outcome;
  }

  /// The list stopped: no pull or settle runs.
  void settled() {
    settling = false;
    settleTo = null;
    if (!tracking) {
      armed.value = false;
      revealing.value = false;
    }
  }

  // A scroll physics call may come during layout: what it tells the host
  // waits for the frame's end there.
  void _later(VoidCallback callback) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => callback());
    } else {
      callback();
    }
  }

  /// Frees the notifiers.
  void dispose() {
    armed.dispose();
    revealing.dispose();
  }
}

/// The list's physics over the platform's while its archive row is hidden:
/// a pull into the row follows the finger by the pull's share, past the
/// row's top by its band; a release reveals the row or sends it back; a
/// fling never pulls.
///
/// | From | Fling or jump toward the top | Stops at |
/// | --- | --- | --- |
/// | at or under the header's collapse ([ChatListArchiveScroll.collapse] under the row) | not a scroll to the top | the collapse: the header collapsed, the first rows under it |
/// | between the row and the collapse, or a scroll to the top | any | under the hidden row: the header open |
final class ChatListArchivePhysics extends ScrollPhysics {
  /// The physics of [scroll] over [parent].
  const ChatListArchivePhysics(this.scroll, {super.parent});

  /// The list's archive scroll.
  final ChatListArchiveScroll scroll;

  @override
  ChatListArchivePhysics applyTo(ScrollPhysics? ancestor) =>
      ChatListArchivePhysics(scroll, parent: buildParent(ancestor));

  bool get _pulls => scroll.pull.policy.pulls && scroll.hidden();

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    scroll.dragging = true;
    if (!_pulls) return super.applyPhysicsToUserOffset(position, offset);
    final top = scroll.top();
    final pixels = position.pixels;
    // A drag down that reaches into the hidden row: the pull.
    if (offset > 0 && pixels - offset < top) {
      scroll.tracking = true;
      var free = 0.0;
      var rest = offset;
      var at = pixels;
      if (at > top) {
        free = at - top;
        rest -= free;
        at = top;
      }
      if (at <= 0 && scroll.pull.policy.band <= 0) {
        return free + super.applyPhysicsToUserOffset(position, rest);
      }
      return free + rest * scroll.pull.followOf(top - at, top);
    }
    return super.applyPhysicsToUserOffset(position, offset);
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (_pulls) {
      final top = scroll.top();
      if (!scroll.tracking && !scroll.settling) {
        // A fling from under the header's collapse stops there: the
        // header stays collapsed; only a drag opens it and pulls.
        final collapsed = top + scroll.collapse();
        if (!scroll.toTop &&
            !scroll.dragging &&
            collapsed > top &&
            position.pixels >= collapsed &&
            value < collapsed) {
          return value - collapsed;
        }
        // Any other from below stops under the hidden row.
        if (position.pixels >= top && value < top) return value - top;
      }
      final band = scroll.pull.policy.band;
      if ((scroll.tracking || scroll.settling) &&
          band > 0 &&
          value < position.minScrollExtent) {
        final floor = position.minScrollExtent - band;
        return value < floor ? value - floor : 0;
      }
    }
    return super.applyBoundaryConditions(position, value);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // The finger lifted (or the list runs on its own): what follows is no
    // drag.
    scroll.dragging = false;
    if (scroll.tracking) {
      final top = scroll.top();
      final reveal = scroll.release() == ArchivePullOutcome.reveal;
      return _settle(position, reveal ? 0.0 : top);
    }
    // Asked again while a pull settles (the list's size changed under it:
    // the reveal drops the room under a short list, rows slide in or out):
    // the same settle from where the list is, never the platform's fling,
    // which would carry the settle's speed past the row.
    if (scroll.settleTo case final to? when scroll.settling) {
      return _settle(position, to);
    }
    return super.createBallisticSimulation(position, velocity);
  }

  Simulation? _settle(ScrollMetrics position, double to) {
    final from = position.pixels;
    if ((from - to).abs() < toleranceFor(position).distance) {
      scroll.settleTo = null;
      return null;
    }
    scroll
      ..settling = true
      ..settleTo = to;
    final duration = from < 0
        ? ChromeArchiveTiming.bandBack(-from, scroll.pull.policy.band)
        : ChromeArchiveTiming.settle.duration;
    return ChatListSettleSimulation(
      from: from,
      to: to,
      duration: scroll.scale(duration),
      curve: ChromeArchiveTiming.settle.curve,
    );
  }
}

/// A move from [from] to [to] over [duration] along [curve]: the list
/// settling after an archive pull.
final class ChatListSettleSimulation extends Simulation {
  /// The move.
  ChatListSettleSimulation({
    required this.from,
    required this.to,
    required this.duration,
    required this.curve,
  });

  /// Where it starts.
  final double from;

  /// Where it ends.
  final double to;

  /// How long it takes.
  final Duration duration;

  /// Its pace.
  final Curve curve;

  double get _seconds =>
      duration.inMicroseconds / Duration.microsecondsPerSecond;

  double _t(double time) =>
      _seconds <= 0 ? 1 : (time / _seconds).clamp(0.0, 1.0);

  @override
  double x(double time) => from + (to - from) * curve.transform(_t(time));

  @override
  double dx(double time) {
    if (_seconds <= 0 || time >= _seconds) return 0;
    const step = 1e-3;
    return (x(time + step) - x(time)) / step;
  }

  @override
  bool isDone(double time) => time >= _seconds;
}

/// The chat list's scroll controller: it starts under a hidden archive row
/// ([initialOffsetOf]) and makes the archive scroll's shifts at layout.
final class ChatListScrollController extends ScrollController {
  /// A controller over [scroll], starting at [initialOffsetOf] read when
  /// the list first lays out.
  ChatListScrollController({
    required this.scroll,
    required this.initialOffsetOf,
  });

  /// The list's archive scroll.
  final ChatListArchiveScroll scroll;

  /// Where the list starts.
  final double Function() initialOffsetOf;

  @override
  double get initialScrollOffset => initialOffsetOf();

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _ChatListScrollPosition(
    scroll: scroll,
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    oldPosition: oldPosition,
    debugLabel: debugLabel,
  );
}

final class _ChatListScrollPosition extends ScrollPositionWithSingleContext {
  _ChatListScrollPosition({
    required this.scroll,
    required super.physics,
    required super.context,
    super.initialPixels,
    super.oldPosition,
    super.debugLabel,
  });

  final ChatListArchiveScroll scroll;
  bool _$disposed = false;

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final from = hasPixels ? pixels : null;
    final shift = scroll.takeShift();
    if (shift != 0) {
      // The row above the rows came or went: they stay where they were.
      correctPixels((pixels + shift).clamp(minScrollExtent, maxScrollExtent));
    }
    // The platform keeps a list in range when its size drops under the
    // offset (rows went): a correction too.
    final applied = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    if (from != null && pixels != from) {
      // A correction tells no one; the listeners (the controller's kept
      // offset, the host's header) hear it once the frame is done.
      final to = pixels;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (_$disposed) return;
        notifyListeners();
        scroll.onCorrected(from, to);
      });
    }
    return applied && shift == 0;
  }

  @override
  void dispose() {
    _$disposed = true;
    super.dispose();
  }
}
