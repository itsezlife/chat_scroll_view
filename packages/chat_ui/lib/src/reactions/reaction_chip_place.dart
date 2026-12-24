import 'package:chrome_foundation/chrome_foundation.dart';

/// Where a message's reaction chips are, which picks their colours.
enum ReactionChipPlace {
  /// In another user's bubble.
  incoming,

  /// In the user's own bubble.
  outgoing,

  /// Under a message without a bubble (a sticker, large emoji), over the
  /// wallpaper.
  outside;

  /// This place's colours of [tokens].
  ReactionChipColors colorsOf(ReactionChipTokens tokens) => switch (this) {
    incoming => tokens.incoming,
    outgoing => tokens.outgoing,
    outside => tokens.outside,
  };
}
