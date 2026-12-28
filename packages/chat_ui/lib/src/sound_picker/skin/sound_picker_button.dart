import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A round button of a sound picker's bars.
class SoundPickerButton extends StatelessWidget {
  /// A button named [label] with [icon] in it.
  const SoundPickerButton({
    required this.label,
    required this.icon,
    required this.extent,
    required this.glyph,
    required this.color,
    required this.press,
    required this.hover,
    required this.onTap,
    super.key,
  });

  /// What it does, for a screen reader.
  final String label;

  /// Its glyph.
  final ChromeIconId icon;

  /// Its side.
  final double extent;

  /// The side of the glyph.
  final double glyph;

  /// The glyph's colour.
  final Color color;

  /// A press.
  final Color press;

  /// Under a mouse.
  final Color hover;

  /// Called on a tap.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    container: true,
    label: label,
    child: ChromeInk(
      color: press,
      hoverColor: hover,
      circleRadius: extent / 2,
      onTap: onTap,
      child: SizedBox.square(
        dimension: extent,
        child: Center(
          child: ChromeIcon(icon, size: glyph, color: color),
        ),
      ),
    ),
  );
}
