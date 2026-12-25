import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// One action row of the desktop message menu: the pointer menu's row with
/// an icon.
///
/// Its label is set in the pointer menu's face at
/// [PointerMenuMetrics.fontSize], [labelPadding] around it, so the row is
/// the font's line height and 16 more; the icon ([iconSize]) sits at
/// [iconOffset] from the row's top start. Text and fill are the pointer
/// menu's ([PointerMenuTokens]): its text at rest, its over text on the over
/// fill under the mouse, its disabled text; the icon in [PointerMenuTokens.
/// arrow], the menu's bold colour. A destructive row takes the palette's
/// destructive colour for both. The press is the pointer ripple
/// ([ChromeInk], in [PointerMenuTokens.ripple]); the fill and the ripple are
/// painted under the label and the icon.
class MessageMenuPointerRow extends StatefulWidget {
  /// A row for [item], chosen by [onTap] (null when the item is disabled).
  const MessageMenuPointerRow({
    required this.item,
    required this.onTap,
    super.key,
  });

  /// The padding around the label.
  static const EdgeInsetsDirectional labelPadding =
      EdgeInsetsDirectional.fromSTEB(54, 8, 17, 8);

  /// Where the icon's top start corner is in the row.
  static const Offset iconOffset = Offset(15, 5);

  /// The icon's size.
  static const double iconSize = 24;

  /// The padding above the first row and below the last of a menu with
  /// icons.
  static const double menuPadding = 5;

  /// The measures of this row for a row the chrome menu family draws.
  static final ChromeMenuStyle menuStyle = ChromeMenuStyle.standard.copyWith(
    rowHeight: PointerMenuMetrics.rowHeight,
    rowInset: iconOffset.dx,
    labelInset: labelPadding.start - iconOffset.dx,
    iconSize: iconSize,
    fontSize: PointerMenuMetrics.fontSize,
  );

  /// The colours of this row for a row the chrome menu family draws.
  static ChromeMenuColors colorsOf(BuildContext context) {
    final tokens = ChromeThemeScope.pointerMenuOf(context);
    final palette = ChromeThemeScope.paletteOf(context);
    return ChromeMenuColors(
      text: tokens.text,
      icon: tokens.arrow,
      destructive: palette.destructive,
      muted: tokens.textDisabled,
      press: tokens.ripple,
      gap: tokens.separator,
      accent: palette.accent,
    );
  }

  /// The action.
  final ChatMessageMenuAction item;

  /// Chooses the action.
  final VoidCallback? onTap;

  @override
  State<MessageMenuPointerRow> createState() => _MessageMenuPointerRowState();
}

class _MessageMenuPointerRowState extends State<MessageMenuPointerRow> {
  var _over = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final tokens = ChromeThemeScope.pointerMenuOf(context);
    final palette = ChromeThemeScope.paletteOf(context);
    final enabled = item.enabled;
    final over = enabled && _over;
    final label = switch ((enabled, item.isDestructive)) {
      (false, _) => tokens.textDisabled,
      (true, true) => palette.destructive,
      (true, false) => over ? tokens.textOver : tokens.text,
    };
    final icon = item.isDestructive ? palette.destructive : tokens.arrow;
    return Semantics(
      button: true,
      enabled: enabled,
      label: item.label,
      excludeSemantics: true,
      child: MouseRegion(
        onEnter: (_) => setState(() => _over = true),
        onExit: (_) => setState(() => _over = false),
        child: ChromeInk(
          kind: ChromeInkKind.pointer,
          color: tokens.ripple,
          hoverColor: tokens.backgroundOver,
          // The over fill and the ripple are opaque: under the label.
          behindChild: true,
          onTap: enabled ? widget.onTap : null,
          child: Stack(
            children: [
              PositionedDirectional(
                start: MessageMenuPointerRow.iconOffset.dx,
                top: MessageMenuPointerRow.iconOffset.dy,
                child: Icon(
                  item.icon,
                  size: MessageMenuPointerRow.iconSize,
                  color: enabled ? icon : tokens.textDisabled,
                ),
              ),
              Padding(
                padding: MessageMenuPointerRow.labelPadding,
                child: Text(
                  item.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: ChromeTypography.of(context).copyWith(
                    fontSize: PointerMenuMetrics.fontSize,
                    color: label,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A separator between the desktop message menu's rows and an entry below
/// them: the pointer menu's, a [PointerMenuMetrics.separatorLine] line in
/// [PointerMenuTokens.separator] across the card, 5 above it and 5 below.
class MessageMenuPointerSeparator extends StatelessWidget {
  /// A separator.
  const MessageMenuPointerSeparator({super.key});

  /// The room above and below the line.
  static const double padding = 5;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: padding),
    child: SizedBox(
      height: PointerMenuMetrics.separatorLine,
      width: double.infinity,
      child: ColoredBox(
        color: ChromeThemeScope.pointerMenuOf(context).separator,
      ),
    ),
  );
}
