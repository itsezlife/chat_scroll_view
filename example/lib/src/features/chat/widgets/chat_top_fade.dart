import 'package:chat_composer/chat_composer.dart' show ComposerBottomFade;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The soft fade under the chat's header: the composer's fade turned
/// upside down, a [fadeHeight] ramp at the **bottom** of [zoneHeight] (the
/// header's band and one more), then the wash up to the top edge, so rows
/// scrolling under the header dim instead of ending in a hard line. In a
/// preview and in the full chat alike.
///
/// Mounted under the header and outside the glass source, as the bottom
/// fade is: the header's glass frosts the rows, not the wash. It takes no
/// press.
class ChatTopFade extends StatelessWidget {
  /// A fade over the top [zoneHeight] of the chat.
  const ChatTopFade({
    required this.zoneHeight,
    this.fadeHeight = ComposerBottomFade.defaultFadeHeight,
    super.key,
  });

  /// From the top edge down to where the fade ends.
  final double zoneHeight;

  /// The ramp from the wash down to nothing: 48.
  final double fadeHeight;

  /// Key of the fade, for a test to find.
  static const ValueKey<String> fadeKey = ValueKey<String>('chat-top-fade');

  @override
  Widget build(BuildContext context) {
    if (zoneHeight <= 0) return const SizedBox.shrink();
    final down = ComposerBottomFade.gradient(
      zoneHeight: zoneHeight,
      color: ChromeThemeScope.composerOf(context).contentFade,
      fadeHeight: fadeHeight,
    );
    return IgnorePointer(
      child: SizedBox(
        key: fadeKey,
        height: zoneHeight,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: down.colors,
              stops: down.stops,
            ),
          ),
        ),
      ),
    );
  }
}
