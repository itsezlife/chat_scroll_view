/// The room above the first row of each menu the chat shows and below its
/// last: the glass menu of the chat header has 5, every classic popup has
/// none (its rows start at the card's edge).
///
/// **Seam:** the looks and styles each site hands the chrome menu; how a
/// look turns its style into laid-out rows is the chrome menu's own test.
library;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/chat_header.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_pages/panel_pages.dart';

void main() {
  // (site, the style its menu measures by, the room above and below).
  final table = <(String, ChromeMenuStyle, double)>[
    ('chat header more-options (glass)', ChatHeader.menuStyle, 5),
    ('pack sheet more-options', PackSheet.menuLook.style, 0),
    ('attach sheet overflow', AttachMenu.overflowLook.style, 0),
    ('attach sheet send hold', AttachMenu.sendLook.style, 0),
    ('attach album switcher', AttachMenu.albumLook.style, 0),
    (
      'media viewer more-options and video settings',
      ChatViewerMenu.look.style,
      0,
    ),
  ];
  for (final (site, style, room) in table) {
    test('$site: $room', () => expect(style.verticalPadding, room));
  }

  test('every site without room is a classic popup', () {
    for (final look in [
      PackSheet.menuLook,
      AttachMenu.overflowLook,
      AttachMenu.sendLook,
      AttachMenu.albumLook,
      ChatViewerMenu.look,
    ]) {
      expect(look, isA<ClassicMenuLook>());
    }
  });
}
