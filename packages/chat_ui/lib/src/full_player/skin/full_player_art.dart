import 'package:chat_ui/src/full_player/skin/full_player_slots.dart';
import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart'
    show MediaAudioRowCell, MediaAudioRowPolicy;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackItem;

/// The picture of a track, a square of [extent]: its cover by the chat's
/// content, or a glyph until there is one.
class FullPlayerArt extends StatelessWidget {
  /// The picture of [item].
  const FullPlayerArt({
    required this.item,
    required this.facts,
    required this.extent,
    required this.radius,
    this.slot,
    this.glyph = 0.5,
    this.overlay,
    super.key,
  });

  /// The track.
  final PlaybackItem item;

  /// What the host knows of it.
  final PlayerBarFacts? facts;

  /// Its side.
  final double extent;

  /// Its corners.
  final double radius;

  /// The host's own picture.
  final FullPlayerArtBuilder? slot;

  /// The share of the side that the glyph takes where there is no cover; 0 for
  /// no glyph.
  final double glyph;

  /// Lies over it, told whether a cover is seen.
  final Widget Function(BuildContext context, {required bool isCovered})?
  overlay;

  /// The content that the cover of [facts] is drawn from; null for none.
  static ContentKey? coverOf(PlayerBarFacts? facts) => switch (facts?.item) {
    final item? => MediaAudioRowCell.coverOf(item, MediaAudioRowPolicy.android),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final cover = coverOf(facts);
    final scope = ContentAssetProvider.maybeOf(context)?.media;
    if (cover == null || scope == null) {
      return _framed(context, null, isCovered: false);
    }
    // The large one is decoded once, however it flies.
    final pixels = (extent * 3).ceil();
    final preset = AssetPreset(
      size: Size.square(extent),
      spec: AssetSpec(pixelWidth: pixels, pixelHeight: pixels),
      profile: const AssetProfile(fit: AssetFit.cover),
    );
    return AssetLoadStateBuilder(
      content: cover.mediaKey,
      preset: preset,
      scope: scope,
      builder: (context, load, _) => _framed(
        context,
        ContentAssetView(content: cover, preset: preset),
        isCovered: load.stage != AssetStage.none,
      ),
    );
  }

  Widget _framed(
    BuildContext context,
    Widget? picture, {
    required bool isCovered,
  }) {
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final stock = Stack(
      fit: StackFit.expand,
      children: [
        if (!isCovered)
          ColoredBox(
            color: tokens.cover,
            child: glyph <= 0
                ? null
                : Center(
                    child: ChromeIcon(
                      ChromeIconId.audio,
                      size: extent * glyph,
                      color: tokens.onCover,
                    ),
                  ),
          ),
        ?picture,
      ],
    );
    return SizedBox.square(
      dimension: extent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            slot?.call(context, item, facts, stock) ?? stock,
            ?overlay?.call(context, isCovered: isCovered || slot != null),
          ],
        ),
      ),
    );
  }
}
