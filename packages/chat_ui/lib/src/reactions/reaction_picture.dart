import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// A reaction's picture at rest, [extent] square, from the app's content
/// ([ContentAssetProvider]). Without one an emoji is drawn as text, and a
/// custom reaction leaves its room.
///
/// An emoji of the set is still. A custom emoji plays when [animate] is on,
/// within the app's playback budget, and stops while it is off screen.
class ReactionPicture extends StatelessWidget {
  /// The picture of [reaction].
  const ReactionPicture({
    required this.reaction,
    required this.set,
    required this.extent,
    this.animate = false,
    this.decoded,
    super.key,
  });

  /// The reaction.
  final Reaction reaction;

  /// Names the reaction's still content; its own key without one.
  final ReactionSet set;

  /// The side.
  final double extent;

  /// Whether a custom emoji plays.
  final bool animate;

  /// The side the content is decoded for, [extent] when null. Two pictures of
  /// one custom emoji decoded alike are at the same moment of its animation.
  final double? decoded;

  /// The font size of an emoji drawn as text, as a part of [extent].
  static const double _textScale = 0.8;

  /// What draws [reaction] at rest under [set].
  static ContentKey contentOf(Reaction reaction, ReactionSet set) =>
      set.contentOf(reaction, ReactionRole.still) ?? reaction.key;

  /// What draws [reaction] where it plays on under [set], a picker's cell:
  /// its idle content, else what it appears with, else what it is at rest.
  static ContentKey playingContentOf(Reaction reaction, ReactionSet set) =>
      set.contentOf(reaction, ReactionRole.idle) ??
      set.contentOf(reaction, ReactionRole.appear) ??
      contentOf(reaction, set);

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: extent,
    child: switch ((ContentAssetProvider.maybeOf(context), reaction)) {
      (final scope?, _) => ContentAssetView(
        content: contentOf(reaction, set),
        scope: scope,
        preset: ContentAssetPresets.keyboardCell(
          extent: decoded ?? extent,
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          animate: switch (reaction) {
            Reaction$Custom() => animate,
            Reaction$Emoji() => false,
          },
        ),
      ),
      (null, Reaction$Emoji(:final emoji)) => Center(
        child: Text(
          emoji,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          textScaler: TextScaler.noScaling,
          style: ChromeTypography.of(
            context,
          ).copyWith(fontSize: extent * _textScale, height: 1),
        ),
      ),
      (null, Reaction$Custom()) => const SizedBox.shrink(),
    },
  );
}
