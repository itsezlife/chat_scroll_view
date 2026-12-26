import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_state.dart';

/// Builds a message from the items of it a playback slot has, playing or
/// paused, for `MediaLayoutInput.playing`; again when one comes or goes, and
/// not as it moves.
///
/// Only a round video's layout depends on it, so a host puts it round the
/// messages that have one.
class MediaPlayingBuilder extends StatefulWidget {
  /// The items among [items] the nearest `MediaItemPlaybackScope` plays;
  /// none without one.
  const MediaPlayingBuilder({
    required this.items,
    required this.builder,
    super.key,
  });

  /// The message's items.
  final List<MediaItem> items;

  /// Builds the message.
  final Widget Function(BuildContext context, Set<MediaItemId> playing) builder;

  @override
  State<MediaPlayingBuilder> createState() => _MediaPlayingBuilderState();
}

class _MediaPlayingBuilderState extends State<MediaPlayingBuilder> {
  Map<MediaItemId, ValueListenable<MediaPlaybackState>> _watched = const {};
  Set<MediaItemId> _playing = const {};

  Set<MediaItemId> _now() => {
    for (final MapEntry(:key, :value) in _watched.entries)
      if (value.value is MediaPlaybackState$Active) key,
  };

  void _changed() {
    final now = _now();
    if (!setEquals(now, _playing)) setState(() => _playing = now);
  }

  void _sync(MediaItemPlayback? playback) {
    final next = {
      if (playback != null)
        for (final item in widget.items) item.id: playback.stateOf(item.id),
    };
    for (final MapEntry(:key, :value) in next.entries) {
      if (!identical(_watched[key], value)) value.addListener(_changed);
    }
    for (final MapEntry(:key, :value) in _watched.entries) {
      if (!identical(next[key], value)) value.removeListener(_changed);
    }
    _watched = next;
    _playing = _now();
  }

  @override
  void dispose() {
    for (final watched in _watched.values) {
      watched.removeListener(_changed);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _sync(MediaItemPlaybackScope.maybeOf(context));
    return widget.builder(context, _playing);
  }
}
