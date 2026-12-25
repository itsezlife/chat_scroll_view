import 'package:chrome_foundation/chrome_foundation.dart' show ChromePalette;
import 'package:flutter/painting.dart' show Color;
import 'package:flutter/services.dart' show Brightness;

/// The colours of the chat list's header the chrome palette has no role for.
abstract final class ChatListHeaderTokens {
  /// The search field's fill over the list: a wash of the text's colour,
  /// stronger on a dark palette.
  static Color fieldFill(ChromePalette palette) => palette.onSurface.withValues(
    alpha: palette.brightness == Brightness.dark ? 0.07 : 0.05,
  );
}
