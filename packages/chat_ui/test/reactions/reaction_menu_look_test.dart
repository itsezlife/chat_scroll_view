/// The look of the reactions' small menus: always of the chips' family.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ReactionChipPolicy;
import 'package:chat_ui/src/reactions/reaction_menu_look.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const web = TargetPlatform.macOS;
  for (final (name, platform, isWeb, compact, touch, dim) in const [
    ('a phone', TargetPlatform.android, false, false, false, 0.2),
    ('a desktop', TargetPlatform.macOS, false, true, false, 0.0),
    ('a wide web window with a mouse', web, true, false, false, 0.0),
    ('a narrow web window with a mouse', web, true, true, false, 0.2),
    ('a wide web window under a finger', web, true, false, true, 0.2),
  ])
    test('$name: ${dim > 0 ? 'zooms out of a dimmed chat' : 'grows'}', () {
      final look = ReactionMenuLook.withChips(
        ReactionChipPolicy.forPlatform(
          platform: platform,
          isWeb: isWeb,
          compactWidth: compact,
          touch: touch,
        ),
        ChromeMenuStyle.standard,
      );
      expect(look.dim, dim);
      expect(
        look.motion.runtimeType,
        (dim > 0 ? const AppearMotion.zoom() : const AppearMotion.grow())
            .runtimeType,
      );
    });
}
