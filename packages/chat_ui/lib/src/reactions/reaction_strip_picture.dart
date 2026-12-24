import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show AssetPlayback, AssetStage;

/// A reaction's picture in a strip, [extent] square, by the set's content
/// roles: its [ReactionRole.appear] content plays once as the slot comes in,
/// and its [ReactionRole.idle] content once each time a pointer comes over
/// it. In between it rests on the first frame of what it played last.
///
/// One that [loops] draws what a picker's cell does instead, on and on: the
/// strip's picture on its way to its cell.
///
/// The still picture ([ReactionPicture]) stands in until a role's content has
/// a frame, for a role without content, and where the platform asks for no
/// animation.
class ReactionStripPicture extends StatefulWidget {
  /// The picture of [reaction].
  const ReactionStripPicture({
    required this.reaction,
    required this.set,
    required this.extent,
    this.loops = false,
    super.key,
  });

  /// The reaction.
  final Reaction reaction;

  /// Names the reaction's content for each role.
  final ReactionSet set;

  /// The side.
  final double extent;

  /// Whether it plays as a picker's cell does.
  final bool loops;

  @override
  State<ReactionStripPicture> createState() => _ReactionStripPictureState();
}

class _ReactionStripPictureState extends State<ReactionStripPicture> {
  ContentAssetScope? _$scope;
  double _ratio = 1;

  // What is drawn, and what will be once it has a frame.
  _Playing? _$shown;
  _Playing? _$coming;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = MediaQuery.disableAnimationsOf(context)
        ? null
        : ContentAssetProvider.maybeOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    if (identical(scope, _$scope) && ratio == _ratio) return;
    _$scope = scope;
    _ratio = ratio;
    _restart();
  }

  @override
  void didUpdateWidget(ReactionStripPicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reaction != oldWidget.reaction ||
        widget.loops != oldWidget.loops ||
        widget.extent != oldWidget.extent) {
      _restart();
    }
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _restart() {
    _stop();
    _play(ReactionRole.appear);
  }

  void _stop() {
    _$shown?.embed.dispose();
    _$coming?.embed.dispose();
    _$shown = _$coming = null;
  }

  // One pass of the content for [role]. A pass under way is left to end.
  void _play(ReactionRole role) {
    final scope = _$scope;
    final content = widget.loops
        ? ReactionPicture.playingContentOf(widget.reaction, widget.set)
        : widget.set.contentOf(widget.reaction, role);
    if (scope == null || content == null || _$coming != null) return;
    if (_$shown case final shown?) {
      if (shown.embed.playback == AssetPlayback.playing) return;
      if (shown.content == content) {
        shown.embed.replay();
        return;
      }
    }
    final coming = _$coming = (
      content: content,
      embed: ContentEmbed(
        scope: scope,
        content: content,
        preset: widget.loops
            ? ContentAssetPresets.keyboardCell(
                extent: widget.extent,
                devicePixelRatio: _ratio,
              )
            : ContentAssetPresets.emojiSticker(
                extent: widget.extent,
                devicePixelRatio: _ratio,
              ),
      ),
    );
    coming.embed.addListener(_onEmbed);
    _onEmbed();
  }

  // The content on its way has a frame: it takes the place of what is shown.
  void _onEmbed() {
    final coming = _$coming;
    if (coming == null ||
        coming.embed.binding.readiness.stage.index <
            AssetStage.firstFrame.index) {
      return;
    }
    coming.embed.removeListener(_onEmbed);
    final before = _$shown;
    setState(() {
      _$shown = coming;
      _$coming = null;
    });
    before?.embed.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    opaque: false,
    onEnter: widget.loops ? null : (_) => _play(ReactionRole.idle),
    child: switch (_$shown) {
      final shown? => CustomPaint(
        size: Size.square(widget.extent),
        painter: _EmbedPainter(shown.embed),
      ),
      null => ReactionPicture(
        reaction: widget.reaction,
        set: widget.set,
        extent: widget.extent,
      ),
    },
  );
}

typedef _Playing = ({ContentKey content, ContentEmbed embed});

class _EmbedPainter extends CustomPainter {
  _EmbedPainter(this.embed) : super(repaint: embed);

  final ContentEmbed embed;

  @override
  void paint(Canvas canvas, Size size) =>
      embed.paint(canvas, Offset.zero & size, const InlineEmbedPaintContext());

  @override
  bool shouldRepaint(_EmbedPainter oldDelegate) =>
      !identical(oldDelegate.embed, embed);
}
