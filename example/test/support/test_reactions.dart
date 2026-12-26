import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_reactions.dart';
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:flutter/animation.dart' show AlwaysStoppedAnimation;
import 'package:flutter/foundation.dart' show ValueListenable;

/// The reactions a test's chat has.
abstract final class TestReactions {
  /// The bundled account's, drawn with the bundled pack, as the app has them
  /// once the in-process server has answered.
  static final AppReactionSet bundled = of(
    AlwaysStoppedAnimation(BundledReactions.all),
  );

  /// The [available] ones, drawn with the bundled pack.
  static AppReactionSet of(ValueListenable<AvailableReactions> available) =>
      AppReactionSet(
        available: available,
        animated: AnimatedEmojiPack.stickerFor,
      );
}
