import 'package:flutter/painting.dart';
import 'package:panel_presentation/panel_presentation.dart';

/// How the composer's panel looks where it does not replace the keyboard: as
/// a popup beside the composer and as a dock at the chat's side.
abstract final class ComposerPanelTokens {
  /// The desktop popup: 345 wide, nine columns of 37, a solid panel with
  /// corners of 8 over a shadow of 5 blur, 1 down, black at 0.25.
  static const AnchoredPopupStyle popup = AnchoredPopupStyle(
    width: 345,
    cornerRadius: 8,
    // The room between the popup and the composer corner it floats over.
    edgeGap: 10,
    surface: AnchoredPopupSurface.solid,
    shadows: <BoxShadow>[
      BoxShadow(color: Color(0x40000000), blurRadius: 5, offset: Offset(0, 1)),
    ],
  );

  /// The dock. No width of its own: a dock nobody has dragged is the policy's
  /// narrowest.
  static const DockedStyle dock = DockedStyle(separator: Color(0x24FFFFFF));
}
