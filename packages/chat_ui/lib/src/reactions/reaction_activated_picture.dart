import 'package:chat_ui/src/reactions/reaction_activation_motion.dart';
import 'package:chat_ui/src/reactions/reaction_flight.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart'
    show AssetPlayback, AssetPreset, AssetStage;

/// A chip's picture, [extent] square: still, and played once, swollen, each
/// time the chat's flight says its reaction was chosen
/// ([ReactionFlightTarget.takeActivation]).
///
/// What plays is the set's [ReactionRole.activate] content, drawn past the
/// picture's own box as [motion] says and faded over the still one when it
/// ends. The still picture stays until that content has a frame, and swells
/// in its place where the set has none. A custom emoji plays in its chip all
/// the time and does no more here; the one that landed goes on in the chip.
class ReactionActivatedPicture extends StatefulWidget {
  /// The picture of [reaction], played for [target].
  const ReactionActivatedPicture({
    required this.reaction,
    required this.set,
    required this.extent,
    required this.motion,
    this.target,
    super.key,
  });

  /// The reaction.
  final Reaction reaction;

  /// Names its still content and the one it plays.
  final ReactionSet set;

  /// The still picture's side.
  final double extent;

  /// How it swells.
  final ReactionActivationMotion motion;

  /// The chip as the flight's landing place; null never plays.
  final ReactionFlightTarget? target;

  @override
  State<ReactionActivatedPicture> createState() =>
      _ReactionActivatedPictureState();
}

class _ReactionActivatedPictureState extends State<ReactionActivatedPicture>
    with SingleTickerProviderStateMixin {
  // Runs from the first frame played to the end of the fade.
  late final Ticker _ticker = createTicker(_onTick);
  Duration _elapsed = Duration.zero;
  Duration? _endedAt;
  ContentEmbed? _$embed;
  // The side a custom emoji is decoded for: the one it flew here with.
  double? _decoded;

  bool get _hasFrame => switch (_$embed) {
    final embed? =>
      embed.binding.readiness.stage.index >= AssetStage.firstFrame.index,
    null => false,
  };

  @override
  void initState() {
    super.initState();
    widget.target?.addListener(_onTarget);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Chosen as this picture came in: a flight's landing puts it here.
    _onTarget();
  }

  @override
  void didUpdateWidget(ReactionActivatedPicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.target, widget.target)) {
      oldWidget.target?.removeListener(_onTarget);
      widget.target?.addListener(_onTarget);
      _onTarget();
    }
    if (oldWidget.reaction != widget.reaction) {
      _decoded = null;
      _stop();
    }
  }

  @override
  void dispose() {
    widget.target?.removeListener(_onTarget);
    _release();
    _ticker.dispose();
    super.dispose();
  }

  void _onTarget() {
    final target = widget.target;
    if (target == null || !target.takeActivation()) return;
    if (target.flown case final flown? when flown != _decoded) {
      if (widget.reaction case Reaction$Custom()) {
        setState(() => _decoded = flown);
      }
    }
    _play();
  }

  void _play() {
    // One under way is left to end.
    if (_$embed != null || _ticker.isActive) return;
    if (widget.reaction case Reaction$Custom()) return;
    final scope = ContentAssetProvider.maybeOf(context);
    final content = widget.set.contentOf(
      widget.reaction,
      ReactionRole.activate,
    );
    if (scope == null || content == null) {
      _ticker.start();
      return;
    }
    final preset = ContentAssetPresets.emojiSticker(
      extent: widget.extent * widget.motion.largest,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    _$embed = ContentEmbed(
      scope: scope,
      content: content,
      preset: AssetPreset(
        size: preset.size,
        spec: preset.spec,
        // From its first frame, the still's, whatever frame the content was
        // left at by a chip that went while it played.
        profile: preset.profile.copyWith(foreground: true),
      ),
    )..addListener(_onEmbed);
    _onEmbed();
  }

  void _onEmbed() {
    if (_hasFrame && !_ticker.isActive) _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final motion = widget.motion;
    _elapsed = elapsed;
    final playing = _$embed?.playback == AssetPlayback.playing;
    if (elapsed >= motion.duration && !playing) _endedAt ??= elapsed;
    if (_endedAt case final at?
        when _$embed == null || elapsed - at >= motion.fade) {
      _stop();
    }
    setState(() {});
  }

  void _stop() {
    _ticker.stop();
    _elapsed = Duration.zero;
    _endedAt = null;
    _release();
  }

  void _release() {
    _$embed?.dispose();
    _$embed = null;
  }

  @override
  Widget build(BuildContext context) {
    final box = Offset.zero & Size.square(widget.extent);
    final frame = widget.motion.frameAt(
      box,
      elapsed: _ticker.isActive ? _elapsed : null,
      hasContent: _$embed != null,
      fading: switch (_endedAt) {
        final at? => _elapsed - at,
        null => null,
      },
    );
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        Transform.scale(
          scale: frame.still.width / box.width,
          child: Opacity(
            opacity: frame.stillOpacity,
            child: ReactionPicture(
              reaction: widget.reaction,
              set: widget.set,
              extent: widget.extent,
              decoded: _decoded,
              animate: true,
            ),
          ),
        ),
        if ((_$embed, frame.played) case (final embed?, final played?))
          CustomPaint(
            key: ReactionActivatedPictureKeys.played,
            painter: _PlayedPainter(
              embed,
              place: played,
              opacity: frame.playedOpacity,
            ),
          ),
      ],
    );
  }
}

/// The keys of the parts of a [ReactionActivatedPicture].
abstract final class ReactionActivatedPictureKeys {
  /// What plays over the still picture, while it does.
  static const Key played = ValueKey('reaction-activation');
}

class _PlayedPainter extends CustomPainter {
  _PlayedPainter(this.embed, {required this.place, required this.opacity})
    : super(repaint: embed);

  final ContentEmbed embed;
  final Rect place;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) =>
      embed.paint(canvas, place, InlineEmbedPaintContext(opacity: opacity));

  @override
  bool shouldRepaint(_PlayedPainter oldDelegate) =>
      !identical(oldDelegate.embed, embed) ||
      oldDelegate.place != place ||
      oldDelegate.opacity != opacity;
}
