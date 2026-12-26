import 'package:content_model/content_model.dart' show MediaItem;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';
import 'package:message_media/src/motion/media_level_blobs.dart';
import 'package:message_media/src/motion/media_waveform_frame.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_level.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_voice_row_policy.dart';

/// The blobs of [look] behind the play control of [item], moving while it
/// plays and until they are gone after it.
///
/// It fills the control's box and paints over its edges. Nothing ticks while
/// the item is at rest, nor under reduced motion, where nothing is drawn.
@internal
class MediaLevelView extends StatefulWidget {
  /// The level of [item] in [state], read as [level] says.
  const MediaLevelView({
    required this.item,
    required this.state,
    required this.level,
    required this.look,
    required this.color,
    super.key,
  });

  /// The item.
  final MediaItem item;

  /// Its playback.
  final ValueListenable<MediaPlaybackState> state;

  /// What the level follows, and how often.
  final MediaRowLevel level;

  /// The blobs.
  final MediaLevelLook look;

  /// Their colour, before the look's opacity.
  final Color color;

  @override
  State<MediaLevelView> createState() => _MediaLevelViewState();
}

class _MediaLevelViewState extends State<MediaLevelView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late MediaLevelBlobs _blobs = widget.look.start();
  final ValueNotifier<int> _frame = ValueNotifier(0);

  // The readings on their way to the screen, each with when it is due.
  final List<(Duration, MediaPlaybackLevel)> _due = [];
  Duration _last = Duration.zero;
  Duration? _read;
  bool _plays = false;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    widget.state.addListener(_onState);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _onState();
  }

  @override
  void didUpdateWidget(MediaLevelView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.state, widget.state)) {
      oldWidget.state.removeListener(_onState);
      widget.state.addListener(_onState);
    }
    if (oldWidget.look != widget.look) {
      _blobs = widget.look.start();
      _plays = false;
    }
    _onState();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _onState() {
    final plays = switch (widget.state.value) {
      MediaPlaybackState$Active(phase: MediaPlaybackPhase.playing) => !_still,
      _ => false,
    };
    if (plays == _plays) return;
    _plays = plays;
    _due.clear();
    _read = null;
    _blobs.listen(MediaPlaybackLevel.silent, playing: plays);
    if (plays && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration now) {
    if (_plays) {
      final read = _read;
      if (read == null || now - read >= widget.level.interval) {
        _read = now;
        _due.add((now + widget.level.delay, _levelNow()));
      }
      while (_due.isNotEmpty && _due.first.$1 <= now) {
        _blobs.listen(_due.removeAt(0).$2, playing: true);
      }
    }
    _blobs.advance(now - _last);
    _last = now;
    if (!_plays && _blobs.isStill) _ticker.stop();
    _frame.value++;
  }

  MediaPlaybackLevel _levelNow() => switch (widget.level.source) {
    MediaLevelSource.none => MediaPlaybackLevel.silent,
    MediaLevelSource.spectrum || MediaLevelSource.peak =>
      MediaItemPlaybackScope.maybeOf(context)?.levelOf(widget.item.id).value ??
          MediaPlaybackLevel.silent,
    MediaLevelSource.waveform => switch (MediaWaveformHeights.waveformOf(
      widget.item,
    )) {
      final waveform? => MediaPlaybackLevel.ofWaveform(
        waveform,
        widget.state.value.fractionOf(widget.item.descriptor.duration),
      ),
      null => MediaPlaybackLevel.silent,
    },
  };

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _BlobsPainter(_blobs, color: widget.color, repaint: _frame),
      size: Size.infinite,
    ),
  );
}

class _BlobsPainter extends CustomPainter {
  _BlobsPainter(this.blobs, {required this.color, super.repaint});

  /// The control's side the looks are sized for.
  static const double extent = 44;

  final MediaLevelBlobs blobs;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final shapes = blobs.shapes;
    if (shapes.isEmpty) return;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / extent);
    for (final shape in shapes) {
      canvas.drawPath(
        shape.path,
        Paint()..color = color.withValues(alpha: color.a * shape.opacity),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BlobsPainter oldDelegate) =>
      !identical(oldDelegate.blobs, blobs) || oldDelegate.color != color;
}
