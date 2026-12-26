import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A measured piece of text: its widest line, its height, its line count
/// and, when the paint must end it early, where it is [cut].
@immutable
final class MediaTextSize {
  /// A measure of [lines] lines, cut at [cut] when set.
  const MediaTextSize({
    required this.width,
    required this.height,
    this.lines = 1,
    this.cut,
    this.lastWidth,
  });

  /// The widest line.
  final double width;

  /// The height of every line together.
  final double height;

  /// The line count.
  final int lines;

  /// Where the shown text ends (an offset into its plain text) when the
  /// paint draws the ellipsis itself: the last shown line ends at a line
  /// break and more text follows. The framework painter draws its ellipsis
  /// only on a line the wrap overflowed, so without the cut a text whose
  /// last shown line is a whole paragraph would end there as if it were
  /// all. Null when the text is drawn as given. The size is the cut text's.
  final int? cut;

  /// Where the last line ends, or null when the measure does not tell.
  final double? lastWidth;

  /// [text] as the paint draws it: as given when [cut] is null, otherwise
  /// its first [cut] characters with the ellipsis on the run the cut ends
  /// in, in that run's style.
  static InlineSpan elide(InlineSpan text, int? cut) {
    if (cut == null) return text;
    var left = cut;
    InlineSpan? take(InlineSpan span) {
      if (left <= 0) return null;
      switch (span) {
        case TextSpan(text: final run, :final children):
          final own = run ?? '';
          if (own.length >= left) {
            final kept = '${own.substring(0, left)}$_ellipsis';
            left = 0;
            return _copy(span, text: kept, children: null);
          }
          left -= own.length;
          final kids = <InlineSpan>[];
          for (final child in children ?? const <InlineSpan>[]) {
            if (take(child) case final kept?) kids.add(kept);
            if (left <= 0) break;
          }
          return _copy(span, text: run, children: kids);
        case PlaceholderSpan():
          left -= 1;
          if (left > 0) return span;
          return TextSpan(
            children: [
              span,
              const TextSpan(text: _ellipsis),
            ],
          );
        default:
          return span;
      }
    }

    return take(text) ?? const TextSpan(text: _ellipsis);
  }

  static const _ellipsis = '…';

  static TextSpan _copy(
    TextSpan span, {
    required String? text,
    required List<InlineSpan>? children,
  }) => TextSpan(
    text: text,
    children: children,
    style: span.style,
    recognizer: span.recognizer,
    mouseCursor: span.mouseCursor,
    onEnter: span.onEnter,
    onExit: span.onExit,
    locale: span.locale,
    spellOut: span.spellOut,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaTextSize &&
      other.width == width &&
      other.height == height &&
      other.lines == lines &&
      other.cut == cut &&
      other.lastWidth == lastWidth;

  @override
  int get hashCode => Object.hash(width, height, lines, cut, lastWidth);

  @override
  String toString() => 'MediaTextSize($width × $height, $lines lines)';
}

/// How the layout step measures text: a span wrapped at a width within a
/// line limit, under a text scaler.
///
/// The layout step is pure, but a file row grows with its name's lines and a
/// card with its text, so it measures. The default
/// ([MediaTextMeasure.painter]) lays the text out with the framework's
/// painter, which is what the cells paint with; a test or a host with a
/// text engine of its own passes another.
abstract interface class MediaTextMeasure {
  /// The framework painter's measure.
  const factory MediaTextMeasure.painter() = _PainterTextMeasure;

  /// [text] scaled by [scaler], at [maxWidth] within [maxLines] (the last
  /// line ending in an ellipsis where [ellipsis] says the paint draws one,
  /// the size's [MediaTextSize.cut] saying where the paint ends the text
  /// for it).
  MediaTextSize measure(
    InlineSpan text, {
    required TextScaler scaler,
    double maxWidth = double.infinity,
    int maxLines = 1,
    bool ellipsis = false,
  });
}

final class _PainterTextMeasure implements MediaTextMeasure {
  const _PainterTextMeasure();

  @override
  MediaTextSize measure(
    InlineSpan text, {
    required TextScaler scaler,
    double maxWidth = double.infinity,
    int maxLines = 1,
    bool ellipsis = false,
  }) {
    final painter = TextPainter(
      text: text,
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: maxLines,
      ellipsis: ellipsis ? '…' : null,
    )..layout(maxWidth: math.max(0, maxWidth));
    final cut = ellipsis ? _cutOf(painter, text) : null;
    if (cut != null) {
      painter
        ..text = MediaTextSize.elide(text, cut)
        ..layout(maxWidth: math.max(0, maxWidth));
    }
    final lines = painter.computeLineMetrics();
    final size = MediaTextSize(
      width: painter.width,
      height: painter.height,
      lines: lines.length.clamp(1, maxLines),
      cut: cut,
      lastWidth: lines.isEmpty ? 0 : lines.last.width,
    );
    painter.dispose();
    return size;
  }

  /// Where [text], laid out in [painter], must be cut for its ellipsis: the
  /// end of its last shown line when that line ends at a line break and
  /// more than blank text follows; null otherwise.
  static int? _cutOf(TextPainter painter, InlineSpan text) {
    if (!painter.didExceedMaxLines) return null;
    final lines = painter.computeLineMetrics();
    if (lines.isEmpty) return null;
    final last = lines.last;
    final inside = painter.getPositionForOffset(
      Offset(last.left + last.width / 2, last.baseline - last.ascent / 2),
    );
    final end = painter.getLineBoundary(inside).end;
    final plain = text.toPlainText(includeSemanticsLabels: false);
    if (end >= plain.length || plain[end] != '\n') return null;
    if (plain.substring(end + 1).trim().isEmpty) return null;
    return end;
  }
}

/// What the layout step measures text with, and the cells paint it with:
/// one base style, one text scaler, the host's media strings and the
/// measure.
///
/// The layout and the paint agree only when both read the same style and
/// scaler, so a host builds the input's text with [MediaLayoutText.of] at
/// the context the media view is built in, and the cells read the same
/// [MediaLayoutText.of] there. The style is the host's chrome typography
/// (`ChromeTypography`), each piece setting its own size and weight over
/// it; the scaler is the platform's (`MediaQuery.textScalerOf`); the strings
/// come from the chrome strings scope (`ChromeStringsScope.mediaOf`).
@immutable
final class MediaLayoutText {
  /// Text of the given parts.
  const MediaLayoutText({
    required this.style,
    required this.scaler,
    required this.strings,
    this.measure = const MediaTextMeasure.painter(),
  });

  /// The text at [context]: the chrome typography, the platform's text
  /// scaler (none where no `MediaQuery` is above), the chrome strings
  /// scope's media strings, measured by [measure].
  factory MediaLayoutText.of(
    BuildContext context, {
    MediaTextMeasure measure = const MediaTextMeasure.painter(),
  }) => MediaLayoutText(
    style: ChromeTypography.of(context),
    scaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
    strings: ChromeStringsScope.mediaOf(context),
    measure: measure,
  );

  /// The base style every piece of text sets its size and weight over.
  final TextStyle style;

  /// The text scaler the text is measured and painted under.
  final TextScaler scaler;

  /// The host's words: the file rows' sizes and labels, what a screen
  /// reader hears.
  final MediaStrings strings;

  /// How the layout measures.
  final MediaTextMeasure measure;

  /// [text] measured under [scaler]; see [MediaTextMeasure.measure].
  MediaTextSize measureOf(
    InlineSpan text, {
    double maxWidth = double.infinity,
    int maxLines = 1,
    bool ellipsis = false,
  }) => measure.measure(
    text,
    scaler: scaler,
    maxWidth: maxWidth,
    maxLines: maxLines,
    ellipsis: ellipsis,
  );

  /// A copy with the given parts replaced.
  MediaLayoutText copyWith({
    TextStyle? style,
    TextScaler? scaler,
    MediaStrings? strings,
    MediaTextMeasure? measure,
  }) => MediaLayoutText(
    style: style ?? this.style,
    scaler: scaler ?? this.scaler,
    strings: strings ?? this.strings,
    measure: measure ?? this.measure,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaLayoutText &&
      other.style == style &&
      other.scaler == scaler &&
      identical(other.strings, strings) &&
      identical(other.measure, measure);

  @override
  int get hashCode => Object.hash(style, scaler, strings, measure);
}
