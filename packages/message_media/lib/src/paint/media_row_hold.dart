import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_state.dart';

/// A place in an item the user points at on its row, which the row shows
/// before the player is there: a held position, or a mouse over the bars.
@immutable
final class MediaRowHold {
  /// A place at [share] of [itemId].
  const MediaRowHold(
    this.itemId,
    this.share, {
    this.movesBar = true,
    this.movesClock = false,
    this.phase,
    this.isHeld = false,
  });

  /// The item.
  final MediaItemId itemId;

  /// Where in it, 0 to 1.
  final double share;

  /// Whether the waveform or the seek line shows it.
  final bool movesBar;

  /// Whether the clock tells it.
  final bool movesClock;

  /// What the row shows the item doing meanwhile, or null for what it does:
  /// one that is silent only while it is held still shows that it plays.
  final MediaPlaybackPhase? phase;

  /// Whether the user has hold of the position, rather than points at it.
  final bool isHeld;

  @override
  bool operator ==(Object other) =>
      other is MediaRowHold &&
      other.itemId == itemId &&
      other.share == share &&
      other.movesBar == movesBar &&
      other.movesClock == movesClock &&
      other.phase == phase &&
      other.isHeld == isHeld;

  @override
  int get hashCode =>
      Object.hash(itemId, share, movesBar, movesClock, phase, isHeld);
}

/// Gives the cells below it the [hold] of their message, so a cell or a slot
/// of a host's follows the user's finger as the stock ones do.
class MediaRowHoldScope extends InheritedWidget {
  /// Provides [hold] to [child] and below.
  const MediaRowHoldScope({
    required this.hold,
    required super.child,
    super.key,
  });

  /// What is pointed at now; null for nothing.
  final ValueListenable<MediaRowHold?> hold;

  /// What is pointed at below the nearest scope, or null without one.
  static ValueListenable<MediaRowHold?>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MediaRowHoldScope>()?.hold;

  /// The state of [id] as its waveform or seek line shows it: the player's,
  /// at the held place while there is one. [total] is the item's length by
  /// its descriptor.
  ///
  /// It is a view over the player's listenable: nothing to dispose, and equal
  /// to the one of an earlier build.
  static ValueListenable<MediaPlaybackState> barOf(
    BuildContext context,
    MediaItemId id, {
    Duration? total,
  }) => _of(context, id, total, _Part.bar);

  /// The same for its clock.
  static ValueListenable<MediaPlaybackState> clockOf(
    BuildContext context,
    MediaItemId id, {
    Duration? total,
  }) => _of(context, id, total, _Part.clock);

  /// The same for its play control, whose place does not matter.
  static ValueListenable<MediaPlaybackState> controlOf(
    BuildContext context,
    MediaItemId id,
  ) => _of(context, id, null, _Part.control);

  static ValueListenable<MediaPlaybackState> _of(
    BuildContext context,
    MediaItemId id,
    Duration? total,
    _Part part,
  ) {
    final state = MediaItemPlaybackScope.maybeOf(context)?.stateOf(id);
    final hold = context
        .dependOnInheritedWidgetOfExactType<MediaRowHoldScope>()
        ?.hold;
    if (state == null || hold == null) return state ?? _idle;
    return _HeldPlayback(state, hold, id, total, part);
  }

  static final ValueListenable<MediaPlaybackState> _idle = ValueNotifier(
    const MediaPlaybackState.idle(),
  );

  @override
  bool updateShouldNotify(MediaRowHoldScope oldWidget) =>
      !identical(hold, oldWidget.hold);
}

enum _Part { bar, clock, control }

@immutable
class _HeldPlayback implements ValueListenable<MediaPlaybackState> {
  const _HeldPlayback(this.state, this.hold, this.id, this.total, this.part);

  final ValueListenable<MediaPlaybackState> state;
  final ValueListenable<MediaRowHold?> hold;
  final MediaItemId id;
  final Duration? total;
  final _Part part;

  @override
  MediaPlaybackState get value {
    final now = state.value;
    final held = hold.value;
    if (held == null || held.itemId != id) return now;
    final shown = held.phase == null ? now : now.during(held.phase!);
    final moves = switch (part) {
      _Part.bar => held.movesBar,
      _Part.clock => held.movesClock,
      _Part.control => false,
    };
    return moves ? shown.at(held.share, total) : shown;
  }

  @override
  void addListener(VoidCallback listener) {
    state.addListener(listener);
    hold.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    state.removeListener(listener);
    hold.removeListener(listener);
  }

  @override
  bool operator ==(Object other) =>
      other is _HeldPlayback &&
      other.state == state &&
      other.hold == hold &&
      other.id == id &&
      other.total == total &&
      other.part == part;

  @override
  int get hashCode => Object.hash(state, hold, id, total, part);
}
