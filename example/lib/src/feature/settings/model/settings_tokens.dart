import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The look the settings pages share.
abstract final class SettingsTokens {
  /// The size of a page's title in its header.
  static const double titleSize = 17.5;

  /// The style of a page's title in its header, under [context].
  static TextStyle titleOf(BuildContext context) =>
      ChromeTypography.of(context).copyWith(
        fontSize: titleSize,
        fontWeight: FontWeight.w600,
        color: ChromeThemeScope.paletteOf(context).onSurface,
      );
}
