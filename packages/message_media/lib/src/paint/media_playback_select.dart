import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_state.dart';

/// Builds from what [select] takes of an item's playback, and again only
/// when that changes: a position tick that changes nothing drawn rebuilds
/// nothing.
@internal
class MediaPlaybackSelect<T> extends StatefulWidget {
  /// Selects from [state].
  const MediaPlaybackSelect({
    required this.state,
    required this.select,
    required this.builder,
    super.key,
  });

  /// The item's playback.
  final ValueListenable<MediaPlaybackState> state;

  /// What the subtree needs of it, compared with `==`.
  final T Function(MediaPlaybackState state) select;

  /// Builds the subtree.
  final Widget Function(BuildContext context, T value) builder;

  /// How [id] plays by the nearest scope; idle for ever without one.
  static ValueListenable<MediaPlaybackState> stateOf(
    BuildContext context,
    MediaItemId id,
  ) => MediaItemPlaybackScope.maybeOf(context)?.stateOf(id) ?? idle;

  /// Of an item nothing plays.
  static final ValueListenable<MediaPlaybackState> idle = ValueNotifier(
    const MediaPlaybackState.idle(),
  );

  @override
  State<MediaPlaybackSelect<T>> createState() => _MediaPlaybackSelectState<T>();
}

class _MediaPlaybackSelectState<T> extends State<MediaPlaybackSelect<T>> {
  late T _value;

  @override
  void initState() {
    super.initState();
    _value = widget.select(widget.state.value);
    widget.state.addListener(_changed);
  }

  @override
  void didUpdateWidget(MediaPlaybackSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_changed);
      widget.state.addListener(_changed);
    }
    _value = widget.select(widget.state.value);
  }

  @override
  void dispose() {
    widget.state.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final next = widget.select(widget.state.value);
    if (next != _value) setState(() => _value = next);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}
