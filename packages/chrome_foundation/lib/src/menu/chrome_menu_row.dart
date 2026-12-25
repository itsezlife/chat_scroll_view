import 'package:chrome_foundation/src/menu/chrome_menu_entry.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_gesture.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_style.dart';
import 'package:chrome_foundation/src/motion/chrome_ink.dart';
import 'package:chrome_foundation/src/theme/chrome_typography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// One chosen row of a **chrome menu**: [ChromeMenuStyle.rowHeight] tall, its
/// icon at [ChromeMenuStyle.rowInset] from the start, its label
/// [ChromeMenuStyle.labelInset] after the icon's start at
/// [ChromeMenuStyle.fontSize], one line, and at its end a check mark or a
/// page row's value. Label and icon take the look's colours, a destructive
/// row the destructive colour; a disabled row is drawn at
/// [ChromeMenuStyle.disabledOpacity]. The row a sliding finger marks takes
/// the press colour.
class ChromeMenuRow extends StatelessWidget {
  /// A row saying [label].
  const ChromeMenuRow({
    required this.label,
    required this.style,
    required this.colors,
    required this.onTap,
    this.icon,
    this.trailing,
    this.detail,
    this.destructive = false,
    this.accented = false,
    this.enabled = true,
    this.hit,
    this.marked,
    super.key,
  });

  /// The row of [action].
  ChromeMenuRow.action(
    ChromeMenuAction action, {
    required this.style,
    required this.colors,
    required this.onTap,
    this.hit,
    this.marked,
  }) : label = action.label,
       detail = action.detail,
       icon = action.icon,
       trailing = switch (action.checked) {
         null => null,
         final checked => _Check(checked: checked),
       },
       destructive = action.destructive,
       accented = action.accented,
       enabled = action.enabled,
       super(key: keyOf(action.id));

  /// The row that opens [page].
  ChromeMenuRow.page(
    ChromeMenuPage page, {
    required this.style,
    required this.colors,
    required this.onTap,
    this.hit,
    this.marked,
  }) : label = page.label,
       detail = null,
       icon = page.icon,
       trailing = page.trailing,
       destructive = false,
       accented = false,
       enabled = page.enabled,
       super(key: keyOf(page.id));

  /// The key of the row of the entry [id] in an open menu, for a test or a
  /// host to find it.
  static ValueKey<String> keyOf(String id) =>
      ValueKey<String>('chrome-menu-row-$id');

  /// The row's words.
  final String label;

  /// Words after the label, smaller and fainter (40% of the label's
  /// colour).
  final String? detail;

  /// The row's glyph.
  final Widget? icon;

  /// What the row shows at its end.
  final Widget? trailing;

  /// Whether the row is drawn in the destructive colour.
  final bool destructive;

  /// Whether the label and the icon take the accent colour (a toggle that
  /// is on); a destructive row stays destructive.
  final bool accented;

  /// Whether the row can be chosen.
  final bool enabled;

  /// The menu's geometry.
  final ChromeMenuStyle style;

  /// The look's colours.
  final ChromeMenuColors colors;

  /// Chooses the row.
  final VoidCallback onTap;

  /// What a sliding finger over this row marks.
  final ChromeMenuHit? hit;

  /// The row a sliding finger marks, if any.
  final ValueListenable<ChromeMenuHit>? marked;

  @override
  Widget build(BuildContext context) {
    final (color, iconColor) = switch ((destructive, accented)) {
      (true, _) => (colors.destructive, colors.destructive),
      (false, true) => (colors.accent, colors.accent),
      (false, false) => (colors.text, colors.icon),
    };
    final row = SizedBox(
      height: style.rowHeight,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: style.rowInset),
        child: Row(
          children: [
            SizedBox(
              width: style.labelInset,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: IconTheme.merge(
                  data: IconThemeData(size: style.iconSize, color: iconColor),
                  child: icon ?? const SizedBox.shrink(),
                ),
              ),
            ),
            Expanded(
              child: switch (detail) {
                null => Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: ChromeTypography.of(
                    context,
                  ).copyWith(fontSize: style.fontSize, color: color),
                ),
                // The label gives way first: the detail (a count) is short.
                final detail => Row(
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: ChromeTypography.of(
                          context,
                        ).copyWith(fontSize: style.fontSize, color: color),
                      ),
                    ),
                    SizedBox(width: style.detailGap),
                    Transform.translate(
                      offset: Offset(0, style.detailDrop),
                      child: Text(
                        detail,
                        maxLines: 1,
                        softWrap: false,
                        style: ChromeTypography.of(context).copyWith(
                          fontSize: style.detailFontSize,
                          color: color.withValues(alpha: color.a * 0.4),
                        ),
                      ),
                    ),
                  ],
                ),
              },
            ),
            if (trailing case final trailing?)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: DefaultTextStyle.merge(
                  style: ChromeTypography.of(
                    context,
                  ).copyWith(fontSize: style.fontSize, color: colors.muted),
                  child: IconTheme.merge(
                    data: IconThemeData(
                      size: style.checkSize,
                      color: colors.accent,
                    ),
                    child: trailing,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final listenable = marked;
    final hit = this.hit;
    return Semantics(
      button: true,
      enabled: enabled,
      label: switch (detail) {
        final detail? => '$label, $detail',
        null => label,
      },
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : style.disabledOpacity,
        child: ChromeInk(
          color: colors.press,
          onTap: enabled ? onTap : null,
          child: switch ((listenable, hit)) {
            (final listenable?, final hit?) =>
              ValueListenableBuilder<ChromeMenuHit>(
                valueListenable: listenable,
                builder: (context, marked, child) => ColoredBox(
                  color: marked == hit ? colors.press : const Color(0x00000000),
                  child: child,
                ),
                child: row,
              ),
            _ => row,
          },
        ),
      ),
    );
  }
}

// A check mark, or its empty slot.
class _Check extends StatelessWidget {
  const _Check({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final size = theme.size ?? 22;
    return SizedBox.square(
      dimension: size,
      child: checked ? CustomPaint(painter: _CheckPainter(theme.color!)) : null,
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.drawPath(
      Path()
        ..moveTo(5 * s, 12.5 * s)
        ..lineTo(10 * s, 17 * s)
        ..lineTo(19 * s, 7.5 * s),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) => oldDelegate.color != color;
}
