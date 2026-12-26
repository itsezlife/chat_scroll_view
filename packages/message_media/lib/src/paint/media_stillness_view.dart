import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/policy/row/media_round_row_policy.dart';

/// Builds a picture that plays by itself with whether it stands still now,
/// because a round video plays with its sound.
@internal
class MediaStillnessView extends StatelessWidget {
  /// The picture of [item] under [stills].
  const MediaStillnessView({
    required this.item,
    required this.stills,
    required this.builder,
    super.key,
  });

  /// The item drawn.
  final MediaItem item;

  /// What stands still.
  final MediaStillness stills;

  /// Builds it.
  final Widget Function(BuildContext context, {required bool stands}) builder;

  @override
  Widget build(BuildContext context) {
    final playback = MediaItemPlaybackScope.maybeOf(context);
    if (playback == null || !stills.holds(item.kind)) {
      return builder(context, stands: false);
    }
    return _RoundSelect(
      round: playback.playingRound,
      itemId: item.id,
      builder: builder,
    );
  }
}

class _RoundSelect extends StatefulWidget {
  const _RoundSelect({
    required this.round,
    required this.itemId,
    required this.builder,
  });

  final ValueListenable<MediaItemId?> round;
  final MediaItemId itemId;
  final Widget Function(BuildContext context, {required bool stands}) builder;

  @override
  State<_RoundSelect> createState() => _RoundSelectState();
}

class _RoundSelectState extends State<_RoundSelect> {
  late bool _stands = _now;

  bool get _now => switch (widget.round.value) {
    null => false,
    final round => round != widget.itemId,
  };

  @override
  void initState() {
    super.initState();
    widget.round.addListener(_changed);
  }

  @override
  void didUpdateWidget(_RoundSelect oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.round, widget.round)) {
      oldWidget.round.removeListener(_changed);
      widget.round.addListener(_changed);
    }
    _stands = _now;
  }

  @override
  void dispose() {
    widget.round.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (_now != _stands) setState(() => _stands = _now);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, stands: _stands);
}
