import 'package:content_model/content_model.dart' show MediaItem;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:flutter/widgets.dart';
import 'package:message_media/src/motion/media_level_blobs.dart';
import 'package:message_media/src/motion/media_waveform_frame.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_level.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_voice_row_policy.dart';
import 'package:mpx_core/mpx_core.dart' show ViewportVisibility;

/// The blobs of [look] behind the play control of [item], moving while it
/// plays and until they are gone after it.
///
/// It fills the control's box and paints over its edges. Nothing ticks, and
/// nothing listens to the level, while the item is at rest, while the control
/// is out of sight (scrolled away, or its page covered), nor under reduced
/// motion, where nothing is drawn. The player reads the sound only while
/// somebody listens.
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

  // Whether the page is in front, and whether the control is in its sight.
  bool _pageShows = true;
  bool _inSight = true;
  bool _watching = false;

  // What tells the level, and what of it is listened to now.
  ValueListenable<MediaPlaybackLevel?>? _level;
  ValueListenable<MediaPlaybackLevel?>? _heard;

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
    _pageShows = TickerMode.valuesOf(context).enabled;
    _findLevel();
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
    if (oldWidget.item.id != widget.item.id ||
        oldWidget.level != widget.level) {
      _findLevel();
    }
    _onState();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    _heard?.removeListener(_onLevel);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _findLevel() {
    _level = switch (widget.level.source) {
      MediaLevelSource.spectrum || MediaLevelSource.peak =>
        MediaItemPlaybackScope.maybeOf(context)?.levelOf(widget.item.id),
      MediaLevelSource.none || MediaLevelSource.waveform => null,
    };
  }

  void _onState() {
    final plays = switch (widget.state.value) {
      MediaPlaybackState$Active(phase: MediaPlaybackPhase.playing) => !_still,
      _ => false,
    };
    if (plays != _plays) {
      _plays = plays;
      _due.clear();
      _read = null;
      _blobs.listen(MediaPlaybackLevel.silent, playing: plays);
      if (!plays && !_ticker.isActive) {
        // Nobody sees it go.
        _blobs = widget.look.start();
        _inSight = true;
        _frame.value++;
      }
    }
    _sync();
  }

  // Moves and listens only in sight.
  void _sync() {
    final shows = _inSight && _pageShows;
    _hear(_plays && shows ? _level : null);
    if (_plays) _watch();
    final moves = shows && (_plays || !_blobs.isStill);
    if (moves == _ticker.isActive) return;
    if (!moves) return _ticker.stop();
    _last = Duration.zero;
    _read = null;
    _due.clear();
    _ticker.start();
  }

  void _hear(ValueListenable<MediaPlaybackLevel?>? level) {
    if (identical(level, _heard)) return;
    _heard?.removeListener(_onLevel);
    _heard = level?..addListener(_onLevel);
  }

  // Looks once a frame, for as long as there are frames: it asks for none.
  void _watch() {
    if (_watching) return;
    _watching = true;
    SchedulerBinding.instance.addPostFrameCallback(_look);
  }

  void _look(Duration _) {
    _watching = false;
    if (!mounted || !_plays) return;
    if (context.findRenderObject() case final RenderBox box) {
      _inSight = ViewportVisibility.of(box).shows;
    }
    _sync();
  }

  void _onLevel() => _take(_last, _heard?.value);

  /// Shows [level], told at [now], when its time has come.
  void _take(Duration now, MediaPlaybackLevel? level) {
    if (_read case final read? when now - read < widget.level.interval) return;
    _read = now;
    _due.add((now + widget.level.delay, level ?? MediaPlaybackLevel.silent));
  }

  void _onTick(Duration now) {
    if (_plays) {
      if (widget.level.source == MediaLevelSource.waveform) {
        _take(now, _waveformLevel);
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

  // What stands in where the player tells none.
  MediaPlaybackLevel get _waveformLevel =>
      switch (MediaWaveformHeights.waveformOf(widget.item)) {
        final waveform? => MediaPlaybackLevel.ofWaveform(
          waveform,
          widget.state.value.fractionOf(widget.item.descriptor.duration),
        ),
        null => MediaPlaybackLevel.silent,
      };

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _BlobsPainter(
        () => _blobs,
        color: widget.color,
        repaint: _frame,
      ),
      size: Size.infinite,
    ),
  );
}

class _BlobsPainter extends CustomPainter {
  _BlobsPainter(this.blobs, {required this.color, super.repaint});

  /// The control's side the looks are sized for.
  static const double extent = 44;

  /// Asked at each painting: they are others after a stop out of sight.
  final ValueGetter<MediaLevelBlobs> blobs;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final shapes = blobs().shapes;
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
  bool shouldRepaint(_BlobsPainter oldDelegate) => oldDelegate.color != color;
}
