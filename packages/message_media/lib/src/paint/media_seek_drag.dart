import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatBodyPartDrag;
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Offset;
import 'package:flutter/scheduler.dart';
import 'package:message_media/src/paint/media_row_hold.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_row_seek.dart';

/// The user's hold on the position of one item of a message: what a drag on
/// its waveform or seek line sends the player, and what the row shows
/// meanwhile.
///
/// One hold at a time. The player hears `beginScrub`, the places the policy
/// has it follow (`MediaRowSeek.live`) or the last one alone, and `endScrub`,
/// whatever ends the hold. A hold that was taken away moves the player
/// nowhere.
@internal
class MediaSeekSession {
  /// A session with no hold.
  MediaSeekSession();

  /// How near the player must be to the place it was sent for the row to
  /// follow it again.
  static const double _arrived = 0.01;

  final ValueNotifier<MediaRowHold?> _hold = ValueNotifier(null);
  final ValueNotifier<bool> _held = ValueNotifier(false);

  ({
    MediaItemId id,
    MediaRowSeek seek,
    MediaItemPlayback playback,
    double grip,
  })?
  _live;
  double _share = 0;
  MediaPlaybackPhase? _phase;
  Duration? _sentAt;
  double? _sent;

  Timer? _settle;
  ValueListenable<MediaPlaybackState>? _awaited;
  Duration? _total;

  /// What the row shows instead of the player's place.
  ValueListenable<MediaRowHold?> get hold => _hold;

  /// Whether a position is held.
  ValueListenable<bool> get isHeld => _held;

  /// The item held, or null.
  MediaItemId? get itemId => _live?.id;

  /// Takes hold of [id], [total] long, by [seek]: the pointer went down at
  /// [press] of its bar and is at [pointer].
  void begin(
    MediaItemId id, {
    required double press,
    required double pointer,
    required MediaRowSeek seek,
    required MediaItemPlayback playback,
    Duration? total,
    Duration? now,
  }) {
    drop();
    final state = playback.stateOf(id).value;
    final from = state.fractionOf(total);
    _phase = switch (state) {
      MediaPlaybackState$Active(:final phase) => phase,
      _ => null,
    };
    _total = total;
    _live = (
      id: id,
      seek: seek,
      playback: playback,
      grip: switch (seek.grip) {
        MediaSeekGrip.pointer => 0,
        MediaSeekGrip.fromPress => from - press,
        MediaSeekGrip.fromTaken => from - pointer,
      },
    );
    _held.value = true;
    playback.beginScrub(id, pauses: seek.pauses);
    move(pointer, now: now);
  }

  /// The pointer is at [pointer] of the bar.
  void move(double pointer, {Duration? now}) {
    final live = _live;
    if (live == null) return;
    final seek = live.seek;
    _share = seek.clamp(pointer + live.grip);
    _show(live.id, seek);
    if (!seek.live || _sent == _share) return;
    final last = _sentAt;
    if (last != null && now != null && now - last < seek.interval) return;
    _sentAt = now;
    _send(live.playback, live.id);
  }

  /// Lets go. The player is sent to the held place, unless the hold was
  /// [cancelled] or the item cannot be moved any more.
  void end({required bool cancelled}) {
    // The tree is being built: a row that goes away, or a list that does.
    // What listens to the player must not hear of it now.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      final ended = _live;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (_live == ended) end(cancelled: cancelled);
      });
      return;
    }
    final live = _live;
    if (live == null) return;
    _live = null;
    _held.value = false;
    final now = live.playback.stateOf(live.id).value;
    final shown = _phase == null ? now : now.during(_phase!);
    final goes = !cancelled && live.seek.allows(shown);
    final plays = goes && live.seek.playsAfter;
    if (goes && _sent != _share) _send(live.playback, live.id);
    live.playback.endScrub(live.id, plays: plays);
    _sent = _sentAt = null;
    if (plays && _phase != null) _phase = MediaPlaybackPhase.playing;
    if (goes && live.seek.settle > Duration.zero) {
      _show(live.id, live.seek);
      _await(live.playback.stateOf(live.id), live.seek.settle);
    } else {
      _hold.value = null;
    }
  }

  /// Shows [hold] of a pointer that holds nothing; a held position goes
  /// first.
  void point(MediaRowHold? hold) {
    if (_live != null || _awaited != null) return;
    _hold.value = hold;
  }

  /// Ends what there is at once.
  void drop() {
    end(cancelled: true);
    _release();
  }

  /// Releases the session, and the player with it once the frame is over.
  void dispose() {
    if (_live case (:final id, seek: _, :final playback, grip: _)) {
      _live = null;
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => playback.endScrub(id),
      );
    }
    _stopWaiting();
    _hold.dispose();
    _held.dispose();
  }

  void _show(MediaItemId id, MediaRowSeek seek) => _hold.value = MediaRowHold(
    id,
    _share,
    movesClock: seek.movesClock,
    phase: _phase,
    isHeld: _held.value,
  );

  void _send(MediaItemPlayback playback, MediaItemId id) {
    _sent = _share;
    playback.seek(id, _share);
  }

  // The row stays where the user let go until the player is there.
  void _await(ValueListenable<MediaPlaybackState> state, Duration atMost) {
    _awaited = state..addListener(_follow);
    _settle = Timer(atMost, _release);
    _follow();
  }

  void _follow() {
    final state = _awaited?.value;
    if (state == null) return;
    final there = (state.fractionOf(_total) - _share).abs() <= _arrived;
    final goesOn = switch (state) {
      MediaPlaybackState$Active(:final phase) => phase == _phase,
      _ => _phase == null,
    };
    if (there && goesOn) _release();
  }

  void _release() {
    _stopWaiting();
    if (_live == null) _hold.value = null;
  }

  void _stopWaiting() {
    _awaited?.removeListener(_follow);
    _awaited = null;
    _settle?.cancel();
    _settle = null;
  }
}

/// The claim of the waveform or the seek line of [item] on a drag.
@internal
@immutable
final class MediaSeekDrag implements ChatBodyPartDrag {
  /// The claim of [item] in the body that is [owner].
  const MediaSeekDrag({
    required this.owner,
    required this.item,
    required this.slop,
    required this.startsAtMousePress,
    this.startsAtPress = false,
  });

  /// Who hears of the drag.
  final MediaSeekDragOwner owner;

  /// The item.
  final MediaItemId item;

  @override
  final double? slop;

  @override
  final bool startsAtMousePress;

  @override
  final bool startsAtPress;

  @override
  void start(Offset press, Offset global) =>
      owner.seekStarted(item, press, global);

  @override
  void update(Offset global) => owner.seekMoved(item, global);

  @override
  void end({required bool cancelled}) =>
      owner.seekEnded(item, cancelled: cancelled);

  @override
  bool operator ==(Object other) =>
      other is MediaSeekDrag &&
      identical(other.owner, owner) &&
      other.item == item &&
      other.slop == slop &&
      other.startsAtMousePress == startsAtMousePress &&
      other.startsAtPress == startsAtPress;

  @override
  int get hashCode =>
      Object.hash(owner, item, slop, startsAtMousePress, startsAtPress);
}

/// The body whose rows [MediaSeekDrag]s start on.
@internal
abstract interface class MediaSeekDragOwner {
  /// The user took hold of [item]'s position: the pointer went down at
  /// [press] and is at [global].
  void seekStarted(MediaItemId item, Offset press, Offset global);

  /// The pointer that holds [item]'s position is at [global].
  void seekMoved(MediaItemId item, Offset global);

  /// The hold on [item]'s position is over.
  void seekEnded(MediaItemId item, {required bool cancelled});
}
