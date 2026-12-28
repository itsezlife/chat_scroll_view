import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// One action row of the Android message menu: 48 tall, its icon (24) at the
/// start 18 in, its label 43 after the icon's start in the regular face at
/// 16, one line; label and icon in the palette's text colour, a destructive
/// row too; a disabled row is drawn at half opacity. The press feedback is
/// the platform's ([ChromeInk]).
class MessageMenuRow extends StatelessWidget {
  /// A row for [item], chosen by [onTap] (null when the item is disabled).
  const MessageMenuRow({required this.item, required this.onTap, super.key});

  /// The row's height.
  static const double height = 48;

  /// The inset at each side.
  static const double inset = 18;

  /// From the icon's start to the label's.
  static const double labelInset = 43;

  /// The icon's size.
  static const double iconSize = 24;

  /// The label's size.
  static const double fontSize = 16;

  /// The opacity of a disabled row.
  static const double disabledOpacity = 0.5;

  /// The action.
  final ChatMessageMenuAction item;

  /// Chooses the action.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final label = palette.onSurface;
    final icon = palette.onSurface;
    return Semantics(
      button: true,
      enabled: item.enabled,
      label: item.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: item.enabled ? 1 : disabledOpacity,
        child: ChromeInk(
          color: palette.onSurface.withAlpha(0x0F),
          onTap: item.enabled ? onTap : null,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: inset),
              child: Row(
                children: [
                  SizedBox(
                    width: labelInset,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Icon(item.icon, size: iconSize, color: icon),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: ChromeTypography.of(
                        context,
                      ).copyWith(fontSize: fontSize, color: label),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
