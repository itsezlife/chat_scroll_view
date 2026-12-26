import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_row_pictures.dart';
import 'package:mpx_core/mpx_core.dart' show ViewportVisibility;

/// The moving picture of a playing item over what stands in for it: any
/// surface that takes the picture over keeps the last frame it was given
/// until the player's own is there, so there is never a hole.
class MediaPictureView extends StatelessWidget {
  /// The picture of [itemId] over [standIn].
  const MediaPictureView({
    required this.itemId,
    required this.standIn,
    this.outset = 0,
    this.pictureKey,
    super.key,
  });

  /// The item.
  final MediaItemId itemId;

  /// What shows until there is a picture, and stays under it.
  final Widget standIn;

  /// How far the picture reaches past the box on every side, to hide the
  /// seam at a clip.
  final double outset;

  /// The key of the picture, while there is one.
  final Key? pictureKey;

  @override
  Widget build(BuildContext context) {
    final playback = MediaItemPlaybackScope.maybeOf(context);
    Widget over(WidgetBuilder? picture) => Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        standIn,
        if (picture != null)
          Positioned(
            key: pictureKey,
            left: -outset,
            top: -outset,
            right: -outset,
            bottom: -outset,
            child: Builder(builder: picture),
          ),
      ],
    );
    if (playback == null) return over(null);
    return ValueListenableBuilder(
      valueListenable: playback.pictureOf(itemId),
      builder: (context, picture, _) => over(picture),
    );
  }
}

/// Reports to the nearest `MediaRowPictures` whether this box shows, while
/// it [reports], and builds with whether the picture of [itemId] is this
/// row's.
@internal
class MediaRowPictureGate extends StatefulWidget {
  /// The gate of a row of [itemId].
  const MediaRowPictureGate({
    required this.itemId,
    required this.reports,
    required this.builder,
    super.key,
  });

  /// The item.
  final MediaItemId itemId;

  /// Whether the item is a slot's.
  final bool reports;

  /// Builds the row's picture.
  final Widget Function(BuildContext context, {required bool hasPicture})
  builder;

  @override
  State<MediaRowPictureGate> createState() => _MediaRowPictureGateState();
}

class _MediaRowPictureGateState extends State<MediaRowPictureGate> {
  MediaRowPictures? _pictures;
  bool _allowed = true;
  bool _screenShows = true;
  bool _has = false;
  bool _watching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = MediaRowPicturesScope.maybeOf(context);
    _allowed = scope?.showsRows ?? true;
    _screenShows = TickerMode.valuesOf(context).enabled;
    if (!identical(scope?.pictures, _pictures)) {
      _leave();
      _pictures = scope?.pictures;
      _has = false;
    }
    _watch();
  }

  @override
  void didUpdateWidget(MediaRowPictureGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemId != widget.itemId) _leave();
    _watch();
  }

  @override
  void dispose() {
    _leave();
    super.dispose();
  }

  // The tree is being built or taken down: who listens hears after it.
  void _leave() {
    final pictures = _pictures;
    if (pictures == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      pictures.withdraw(this);
    });
  }

  // Looks once a frame, for as long as there are frames: it asks for none.
  void _watch() {
    if (_watching || _pictures == null) return;
    if (!widget.reports && !_has) return;
    _watching = true;
    SchedulerBinding.instance.addPostFrameCallback(_look);
  }

  void _look(Duration _) {
    _watching = false;
    final pictures = _pictures;
    if (!mounted || pictures == null) return;
    final box = context.findRenderObject();
    final place = widget.reports && _allowed && _screenShows && box is RenderBox
        ? ViewportVisibility.of(box)
        : ViewportVisibility.unseen;
    pictures.report(this, widget.itemId, shows: place.shows, rect: place.rect);
    final has = pictures.has(this, widget.itemId);
    if (has != _has) setState(() => _has = has);
    _watch();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, hasPicture: _pictures == null || _has);
}
