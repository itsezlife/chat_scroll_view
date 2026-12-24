import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// A reaction's still picture, [extent] square, from the app's content
/// ([ContentAssetProvider]). Without one an emoji is drawn as text, and a
/// custom reaction leaves its room.
class ReactionPicture extends StatelessWidget {
  /// The picture of [reaction].
  const ReactionPicture({
    required this.reaction,
    required this.set,
    required this.extent,
    super.key,
  });

  /// The reaction.
  final Reaction reaction;

  /// Names the reaction's still content; its own key without one.
  final ReactionSet set;

  /// The side.
  final double extent;

  /// The font size of an emoji drawn as text, as a part of [extent].
  static const double _textScale = 0.8;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: extent,
    child: switch ((ContentAssetProvider.maybeOf(context), reaction)) {
      (final scope?, _) => ContentAssetView(
        content: set.contentOf(reaction, ReactionRole.still) ?? reaction.key,
        scope: scope,
        preset: ContentAssetPresets.keyboardCell(
          extent: extent,
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          animate: false,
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
