import 'dart:math' as math;

import 'package:chrome_foundation/src/menu/chrome_menu_entry.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_gesture.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_row.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_style.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:chrome_foundation/src/theme/chrome_typography.dart';
import 'package:flutter/widgets.dart';

/// The pages of one **chrome menu** and the row a held finger marks: what
/// the overlay menu (`ChromeMenu.show`) and the embedded body
/// (`ChromeMenuBody`) share. Not exported: each owner drives it through the
/// one gesture table (`ChromeMenuGesture`).
final class ChromeMenuPager {
  /// The pages of a menu whose first rows are [entries], measured by
  /// [style].
  ChromeMenuPager({
    required List<ChromeMenuEntry> entries,
    required this.style,
  }) {
    pages.add((entries: entries, backLabel: null));
  }

  /// What the rows measure.
  final ChromeMenuStyle style;

  /// The pages shown: the root's rows first, each page opened on top.
  final List<({List<ChromeMenuEntry> entries, String? backLabel})> pages = [];

  /// The row under a held finger.
  final ValueNotifier<ChromeMenuHit> marked = ValueNotifier(
    const ChromeMenuHit.none(),
  );

  /// The rows' boxes, for a sliding finger: entry index to its row's key.
  final Map<int, GlobalKey> rowKeys = {};

  /// The back row's box.
  final GlobalKey backKey = GlobalKey();

  /// The key of the row at [index] of the page shown, made once per page.
  GlobalKey keyOf(int index) => rowKeys.putIfAbsent(index, GlobalKey.new);

  /// The rows of the page shown.
  List<ChromeMenuEntry> get page => pages.last.entries;

  /// Opens the page at [row] of the page shown; false when it is no page.
  bool push(int row) {
    if (page[row] case ChromeMenuPage(:final entries, :final backLabel)) {
      pages.add((entries: entries, backLabel: backLabel));
      rowKeys.clear();
      return true;
    }
    return false;
  }

  /// Closes the page shown; false on the root.
  bool pop() {
    if (pages.length < 2) return false;
    pages.removeLast();
    rowKeys.clear();
    return true;
  }

  /// Puts [entries] in place of the root's rows.
  void replaceRoot(List<ChromeMenuEntry> entries) {
    if (pages.length == 1) rowKeys.clear();
    pages[0] = (entries: entries, backLabel: null);
  }

  /// The style for a page of [entries]: a page with no icon (and no back
  /// row, whose arrow is one) puts its labels at the row's inset, with no
  /// empty icon slot before them.
  ChromeMenuStyle styleOf(
    List<ChromeMenuEntry> entries, {
    required bool hasBack,
  }) {
    final iconed =
        hasBack ||
        entries.any(
          (entry) => switch (entry) {
            ChromeMenuAction(:final icon) ||
            ChromeMenuPage(:final icon) => icon != null,
            _ => false,
          },
        );
    return iconed ? style : style.copyWith(labelInset: 0);
  }

  /// What lies under [global]: a row of the page shown, its back row, or
  /// nothing.
  ChromeMenuHit hitAt(Offset global) {
    bool contains(GlobalKey key) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) return false;
      return (Offset.zero & box.size).contains(box.globalToLocal(global));
    }

    if (pages.length > 1 && contains(backKey)) {
      return const ChromeMenuHit.back();
    }
    for (final MapEntry(key: index, value: key) in rowKeys.entries) {
      if (index >= page.length || !contains(key)) continue;
      final entry = page[index];
      if (!entry.isChoosable) return const ChromeMenuHit.none();
      return switch (entry) {
        ChromeMenuPage() => ChromeMenuHit.page(index),
        _ => ChromeMenuHit.action(index),
      };
    }
    return const ChromeMenuHit.none();
  }

  /// The page shown's natural size: the widest row (at least the style's
  /// width, at most [maxWidth] and the style's) by the rows' heights.
  Size sizeOf(BuildContext context, double maxWidth) {
    final shown = pages.last;
    final style = styleOf(shown.entries, hasBack: shown.backLabel != null);
    final textStyle = ChromeTypography.of(
      context,
    ).copyWith(fontSize: style.fontSize);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double labelWidth(String label, {double? fontSize}) {
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: fontSize == null
              ? textStyle
              : textStyle.copyWith(fontSize: fontSize),
        ),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final rowExtra = style.rowInset * 2 + style.labelInset;
    var width = style.minWidth;
    var height = style.verticalPadding * 2;
    if (shown.backLabel case final back?) {
      width = math.max(width, rowExtra + labelWidth(back));
      height += style.rowHeight;
    }
    for (final entry in shown.entries) {
      switch (entry) {
        case ChromeMenuAction(:final label, :final checked, :final detail):
          final check = checked == null ? 0 : style.checkSize + 8;
          final after = detail == null
              ? 0
              : style.detailGap +
                    labelWidth(detail, fontSize: style.detailFontSize);
          width = math.max(width, rowExtra + labelWidth(label) + after + check);
          height += style.rowHeight;
        case ChromeMenuPage(:final label, :final trailing):
          final end = trailing == null ? 0 : style.checkSize * 2;
          width = math.max(width, rowExtra + labelWidth(label) + end);
          height += style.rowHeight;
        case ChromeMenuGap():
          height += style.gapHeight;
        case ChromeMenuSubheader():
          height += style.subheaderHeight;
        case ChromeMenuCustom(height: final rowHeight, :final minWidth):
          width = math.max(width, minWidth ?? 0);
          height += rowHeight;
      }
    }
    return Size(
      math.min(math.min(width.ceilToDouble(), style.maxWidth), maxWidth),
      height,
    );
  }

  /// Lets go of the mark.
  void dispose() => marked.dispose();
}

/// The colours of the rows of the menu around a context, for a custom row.
class ChromeMenuRowsScope extends InheritedWidget {
  /// The rows' [colors] around [child].
  const ChromeMenuRowsScope({
    required this.colors,
    required super.child,
    super.key,
  });

  /// The rows' colours.
  final ChromeMenuColors colors;

  @override
  bool updateShouldNotify(ChromeMenuRowsScope oldWidget) =>
      oldWidget.colors != colors;
}

/// The colours of the menu a custom row is drawn in.
abstract final class ChromeMenuScope {
  /// The row colours of the menu around [context], or null outside one.
  static ChromeMenuColors? colorsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChromeMenuRowsScope>()?.colors;
}

/// The rows of the page shown, which slide in from the side a page opens
/// on.
class ChromeMenuPageRows extends StatelessWidget {
  /// The rows of [pager]'s page shown, tapped through [onTap]; a custom row
  /// gets [handle].
  const ChromeMenuPageRows({
    required this.pager,
    required this.handle,
    required this.onTap,
    required this.colors,
    required this.height,
    required this.width,
    required this.slide,
    super.key,
  });

  /// The pages.
  final ChromeMenuPager pager;

  /// What a custom row may ask of its menu.
  final ChromeMenuRowHandle handle;

  /// A row tapped.
  final ValueChanged<ChromeMenuHit> onTap;

  /// The rows' colours.
  final ChromeMenuColors colors;

  /// The menu's height now.
  final double height;

  /// The page's width.
  final double width;

  /// How far the rows are from their place, as a fraction of the width
  /// (positive: coming in from the end).
  final double slide;

  @override
  Widget build(BuildContext context) {
    final page = pager.pages.last;
    final style = pager.styleOf(page.entries, hasBack: page.backLabel != null);
    final entries = page.entries;
    final rows = <Widget>[
      if (page.backLabel case final back?)
        KeyedSubtree(
          key: pager.backKey,
          child: ChromeMenuRow(
            key: const ValueKey('chrome-menu-back'),
            label: back,
            icon: const _BackGlyph(),
            style: style,
            colors: colors,
            hit: const ChromeMenuHit.back(),
            marked: pager.marked,
            onTap: () => onTap(const ChromeMenuHit.back()),
          ),
        ),
      for (var i = 0; i < entries.length; i++)
        switch (entries[i]) {
          final ChromeMenuAction action => KeyedSubtree(
            key: pager.keyOf(i),
            child: ChromeMenuRow.action(
              action,
              style: style,
              colors: colors,
              hit: ChromeMenuHit.action(i),
              marked: pager.marked,
              onTap: () => onTap(ChromeMenuHit.action(i)),
            ),
          ),
          final ChromeMenuPage pageRow => KeyedSubtree(
            key: pager.keyOf(i),
            child: ChromeMenuRow.page(
              pageRow,
              style: style,
              colors: colors,
              hit: ChromeMenuHit.page(i),
              marked: pager.marked,
              onTap: () => onTap(ChromeMenuHit.page(i)),
            ),
          ),
          ChromeMenuGap() => SizedBox(
            height: style.gapHeight,
            // Between cards the screen shows.
            child: style.cards == null ? ColoredBox(color: colors.gap) : null,
          ),
          ChromeMenuSubheader(:final label) => SizedBox(
            height: style.subheaderHeight,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: style.rowInset,
                end: style.rowInset,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ChromeTypography.of(context).copyWith(
                    fontSize: style.subheaderFontSize,
                    color: colors.muted,
                  ),
                ),
              ),
            ),
          ),
          ChromeMenuCustom(:final builder, height: final rowHeight) =>
            KeyedSubtree(
              key: pager.keyOf(i),
              child: SizedBox(
                height: rowHeight,
                child: Builder(builder: (context) => builder(context, handle)),
              ),
            ),
        },
    ];
    final column = SizedBox(
      height: height,
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(vertical: style.verticalPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: switch (style.cards) {
            final cards? => _onCards(context, cards, entries, rows),
            null => rows,
          },
        ),
      ),
    );
    if (slide == 0) return column;
    return FractionalTranslation(
      translation: Offset(
        Directionality.of(context) == TextDirection.rtl ? -slide : slide,
        0,
      ),
      child: Opacity(opacity: (1 - slide.abs()).clamp(0.0, 1.0), child: column),
    );
  }

  /// [rows] with those between two gaps on a card of their own.
  List<Widget> _onCards(
    BuildContext context,
    ChromeMenuCards cards,
    List<ChromeMenuEntry> entries,
    List<Widget> rows,
  ) {
    final surface = ChromeThemeScope.paletteOf(context).surface;
    // The row back to the page before is none of the entries.
    final before = rows.length - entries.length;
    final column = <Widget>[];
    var group = <Widget>[];
    var isCustom = true;
    void close() {
      if (group.isEmpty) return;
      final radius = BorderRadius.circular(
        isCustom ? cards.customRadius : cards.radius,
      );
      column.add(
        _Card(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: radius,
            boxShadow: cards.shadows,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: group,
            ),
          ),
        ),
      );
      group = [];
      isCustom = true;
    }

    for (final (index, row) in rows.indexed) {
      final entry = index < before ? null : entries[index - before];
      if (entry is ChromeMenuGap) {
        close();
        column.add(row);
        continue;
      }
      group.add(row);
      isCustom = isCustom && entry is ChromeMenuCustom;
    }
    close();
    return column;
  }
}

class _BackGlyph extends StatelessWidget {
  const _BackGlyph();

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(theme.size ?? 24),
      painter: _BackArrowPainter(theme.color ?? const Color(0xFF000000)),
    );
  }
}

class _BackArrowPainter extends CustomPainter {
  const _BackArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawLine(Offset(5 * s, 12 * s), Offset(19 * s, 12 * s), paint)
      ..drawPath(
        Path()
          ..moveTo(11 * s, 6 * s)
          ..lineTo(5 * s, 12 * s)
          ..lineTo(11 * s, 18 * s),
        paint,
      );
  }

  @override
  bool shouldRepaint(_BackArrowPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// The card of a group.
class _Card extends StatelessWidget {
  const _Card({required this.decoration, required this.child});

  final BoxDecoration decoration;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: ChromeMenuCards.cardKey,
    decoration: decoration,
    child: child,
  );
}
