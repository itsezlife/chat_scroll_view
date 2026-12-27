import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_round_scan.dart';

/// Where a held side of a round video has run it.
@immutable
final class MediaRoundScanState {
  /// [itemId] moved by [moved] so far, [forward] or back.
  const MediaRoundScanState(
    this.itemId, {
    required this.forward,
    required this.moved,
    this.share,
  });

  /// The item.
  final MediaItemId itemId;

  /// Which way.
  final bool forward;

  /// How far, as the picture tells it.
  final Duration moved;

  /// Where in the item the position is held, 0 to 1; null while the item
  /// runs by itself, only faster.
  final double? share;

  @override
  bool operator ==(Object other) =>
      other is MediaRoundScanState &&
      other.itemId == itemId &&
      other.forward == forward &&
      other.moved == moved &&
      other.share == share;

  @override
  int get hashCode => Object.hash(itemId, forward, moved, share);
}

/// One hold of a side of a playing round: what it asks of the player as time
/// goes by, and what the picture shows of it ([state]).
///
/// The time is its owner's ([advance]), so it holds no clock and draws
/// nothing: a host with a picture of its own drives it the same way. It ends
/// by itself at either end of the item and when the item leaves its slot.
final class MediaRoundScanSession {
  /// A session that holds nothing.
  MediaRoundScanSession();

  final ValueNotifier<MediaRoundScanState?> _state = ValueNotifier(null);

  _Live? _live;

  /// The hold there is, or null.
  ValueListenable<MediaRoundScanState?> get state => _state;

  /// Takes hold of [id], [total] long by its descriptor, and whether it did:
  /// not while another hold lasts, nor an item that is in no slot or whose
  /// length nobody knows.
  bool begin(
    MediaItemId id, {
    required bool forward,
    required MediaRoundScan scan,
    required MediaItemPlayback playback,
    Duration? total,
  }) {
    if (_live != null) return false;
    final of = playback.stateOf(id);
    final now = of.value;
    if (now is! MediaPlaybackState$Active) return false;
    final length = now.duration ?? total;
    if (length == null || length <= Duration.zero) return false;
    final live = _live = _Live(
      id: id,
      forward: forward,
      scan: scan,
      playback: playback,
      of: of,
      length: length,
      from: now.position,
      runs: forward && now.phase == MediaPlaybackPhase.playing,
    );
    of.addListener(_onPlayer);
    if (live.runs) _setRate(live);
    _show(live);
    return true;
  }

  /// [dt] went by.
  void advance(Duration dt) {
    final live = _live;
    if (live == null) return;
    live.moved += dt * live.scan.stepAt(live.held).jump;
    live.held += dt;
    if (live.runs) {
      _setRate(live);
      _show(live);
      return;
    }
    if (live.isAtEnd) {
      end();
      return;
    }
    _show(live);
    live.sinceJump += dt;
    if (live.sinceJump >= live.scan.interval) {
      live.sinceJump = Duration.zero;
      live.playback.seek(live.id, live.share);
    }
  }

  /// Lets go: the player goes on from where it was run to, at the speed it
  /// had.
  void end() {
    final live = _live;
    if (live == null) return;
    _live = null;
    live.of.removeListener(_onPlayer);
    if (live.runs) {
      live.playback.scan(live.id, null);
    } else if (live.moved > Duration.zero) {
      live.playback.seek(live.id, live.share);
    }
    _state.value = null;
  }

  /// Releases the session. The player is let go of too.
  void dispose() {
    end();
    _state.dispose();
  }

  void _onPlayer() {
    final live = _live;
    if (live != null && live.of.value is! MediaPlaybackState$Active) {
      if (!live.runs) live.moved = Duration.zero;
      end();
    }
  }

  void _setRate(_Live live) {
    final rate = live.scan.stepAt(live.held).rate;
    if (rate == live.rate) return;
    live.rate = rate;
    live.playback.scan(live.id, rate);
  }

  void _show(_Live live) => _state.value = MediaRoundScanState(
    live.id,
    forward: live.forward,
    moved: live.moved,
    share: live.runs ? null : live.share,
  );
}

class _Live {
  _Live({
    required this.id,
    required this.forward,
    required this.scan,
    required this.playback,
    required this.of,
    required this.length,
    required this.from,
    required this.runs,
  });

  final MediaItemId id;
  final bool forward;
  final MediaRoundScan scan;
  final MediaItemPlayback playback;
  final ValueListenable<MediaPlaybackState> of;
  final Duration length;
  final Duration from;

  /// Whether it plays on, faster, rather than jumps.
  final bool runs;

  Duration held = Duration.zero;
  Duration moved = Duration.zero;
  Duration sinceJump = Duration.zero;
  double? rate;

  Duration get target => forward ? from + moved : from - moved;

  /// Whether it can go no further its way.
  bool get isAtEnd => forward ? target >= length : target <= Duration.zero;

  double get share =>
      (target.inMicroseconds / length.inMicroseconds).clamp(0.0, 1.0);
}
