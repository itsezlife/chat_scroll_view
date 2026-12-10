import 'dart:math' as math;

import 'package:content_model/content_model.dart' as model;
import 'package:flutter/widgets.dart';
import 'package:flutter_md/flutter_md.dart';

/// A row's preview words as the markdown engine's spans, and the cut that
/// keeps them to one line.
///
/// The preview is drawn by the engine the message bodies are drawn by, so a
/// spoiler moves the same dust and an inline emoji is the same embed. Its
/// spans are built straight from the rich text, never through markdown
/// source: there is nothing to parse, and no escape can go wrong.
///
/// | Entity | Span |
/// | --- | --- |
/// | bold, italic, underline, strike, spoiler | the engine's style of the same name |
/// | inline content (a custom emoji) | an image of the content's key, drawn as an inline embed (its alt text without one) |
/// | code, links, mentions, hashtags, block entities | plain words |
/// | the prefix ("Draft: ", "Ann: ") | a mention span: the theme's mention colour is the prefix colour, and nothing in the body is a mention |
///
/// The engine lays text out without a line limit, so the one line is made
/// before it draws, as the reference's dialog cell does: the words are
/// measured, and when they run past the width they are cut at the last
/// character that leaves room for an ellipsis and a slack, and "…" is added.
abstract final class ChatListPreviewMarkdown {
  /// Room kept free at the end of a cut line, so a measure a little short of
  /// the drawn width (an embed that resolves differently) still keeps one
  /// line.
  static const double cutSlack = 12;

  /// The ellipsis a cut line ends with.
  static const String ellipsis = '…';

  /// How many times the font's height an inline embed is wide: the
  /// content scope's inline preset.
  static const double embedPerLine = 1.2;

  /// The spans of [prefix] (followed by ": ") and [body], line breaks read
  /// as spaces.
  static List<MD$Span> spansOf({String? prefix, model.RichText? body}) {
    final spans = <MD$Span>[];
    var at = 0;
    void add(String text, MD$Style style, [Map<String, Object?>? extra]) {
      if (text.isEmpty) return;
      spans.add(
        MD$Span(
          start: at,
          end: at + text.length,
          text: text,
          style: style,
          extra: extra,
        ),
      );
      at += text.length;
    }

    if (prefix case final prefix?) add('$prefix: ', MD$Style.mention);
    if (body case final body?) {
      // One code unit for one: the entities' offsets stay valid.
      final plain = body.plain.replaceAll(RegExp('[\n\r]'), ' ');
      final cuts = <int>{0, plain.length};
      for (final entity in body.entities) {
        cuts
          ..add(entity.offset.clamp(0, plain.length))
          ..add(entity.end.clamp(0, plain.length));
      }
      final points = cuts.toList()..sort();
      for (var i = 0; i + 1 < points.length; i++) {
        final start = points[i];
        final end = points[i + 1];
        var style = MD$Style.none;
        model.ContentKey? embed;
        for (final entity in body.entities) {
          if (entity.offset > start || entity.end < end) continue;
          switch (entity.kind) {
            case model.EntityKind$InlineContent(:final key):
              embed = key;
            case model.EntityKind$Style(style: final kind):
              style = style.add(switch (kind) {
                model.EntityStyle.bold => MD$Style.bold,
                model.EntityStyle.italic => MD$Style.italic,
                model.EntityStyle.underline => MD$Style.underline,
                model.EntityStyle.strike => MD$Style.strikethrough,
                model.EntityStyle.spoiler => MD$Style.spoiler,
                // Code reads as plain words in the line's face, a quote as
                // its words.
                _ => MD$Style.none,
              });
            default:
              break;
          }
        }
        final text = plain.substring(start, end);
        switch (embed) {
          case final key?:
            add(text, style.add(MD$Style.image), {
              'type': 'image',
              'src': key.encoded,
              'url': key.encoded,
            });
          case null:
            add(text, style);
        }
      }
    }
    return List.unmodifiable(spans);
  }

  /// One paragraph of [spans].
  static Markdown markdownOf(List<MD$Span> spans) {
    final text = spans.map((span) => span.text).join();
    return Markdown(
      markdown: text,
      blocks: [MD$Paragraph(text: text, spans: spans)],
    );
  }

  /// How [spans] fit [maxWidth] on one line in [theme]: the spans to draw
  /// (cut, with the ellipsis, when they run past it), the line's width and
  /// height.
  ///
  /// [embeds] says whether an image span is drawn as an inline embed (a box
  /// [embedPerLine] times the font's height) or as its alt text.
  static ChatListPreviewFit fit(
    List<MD$Span> spans, {
    required MarkdownThemeData theme,
    required double maxWidth,
    required bool embeds,
  }) {
    final measure = _Measure(spans, theme: theme, embeds: embeds);
    try {
      final width = measure.painter.width;
      final height = measure.painter.height;
      if (width <= maxWidth || spans.isEmpty) {
        return ChatListPreviewFit(spans: spans, width: width, height: height);
      }
      final room = maxWidth - cutSlack - measure.ellipsisWidth;
      final cut = measure.lastOffsetWithin(math.max(0, room));
      return ChatListPreviewFit(
        spans: _cut(spans, measure.modelOffsetOf(cut)),
        width: maxWidth,
        height: height,
        cut: true,
      );
    } finally {
      measure.dispose();
    }
  }

  // [spans] up to [end] in their text, an image cut through left out, then
  // the ellipsis.
  static List<MD$Span> _cut(List<MD$Span> spans, int end) {
    final kept = <MD$Span>[];
    var at = 0;
    for (final span in spans) {
      if (at >= end) break;
      final take = math.min(span.text.length, end - at);
      final image = span.style.contains(MD$Style.image);
      if (take == span.text.length) {
        kept.add(span);
      } else if (!image && take > 0) {
        kept.add(
          MD$Span(
            start: span.start,
            end: span.start + take,
            text: span.text.substring(0, take),
            style: span.style,
            extra: span.extra,
          ),
        );
      }
      at += span.text.length;
    }
    // A space before the ellipsis reads as a gap; the reference trims it.
    if (kept case [..., final tail] when tail.text.endsWith(' ')) {
      final trimmed = tail.text.trimRight();
      kept.removeLast();
      if (trimmed.isNotEmpty) {
        kept.add(
          MD$Span(
            start: tail.start,
            end: tail.start + trimmed.length,
            text: trimmed,
            style: tail.style,
            extra: tail.extra,
          ),
        );
      }
    }
    final from = kept.isEmpty ? 0 : kept.last.end;
    return List.unmodifiable([
      ...kept,
      MD$Span(start: from, end: from + ellipsis.length, text: ellipsis),
    ]);
  }
}

/// [ChatListPreviewMarkdown.fit]'s answer.
@immutable
final class ChatListPreviewFit {
  /// The spans to draw, [width] × [height].
  const ChatListPreviewFit({
    required this.spans,
    required this.width,
    required this.height,
    this.cut = false,
  });

  /// The spans to draw: the given ones, or the cut ones and the ellipsis.
  final List<MD$Span> spans;

  /// The line's width as measured.
  final double width;

  /// The line's height.
  final double height;

  /// Whether the words were cut.
  final bool cut;
}

// The one-line measure of the spans, with the engine's own styles: each text
// span is the engine's paragraph of that span, an embed a placeholder of its
// size.
final class _Measure {
  _Measure(this.spans, {required this.theme, required bool embeds}) {
    final children = <InlineSpan>[];
    final placeholders = <PlaceholderDimensions>[];
    final side = embeds ? _embedSide(theme) : null;
    for (final span in spans) {
      if ((side, span.style.contains(MD$Style.image)) case (
        final side?,
        true,
      )) {
        children.add(
          const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: SizedBox.shrink(),
          ),
        );
        placeholders.add(
          PlaceholderDimensions(
            size: Size.square(side),
            alignment: PlaceholderAlignment.middle,
          ),
        );
        _lengths.add((painter: 1, model: span.text.length));
        continue;
      }
      // Without an embed the engine shows an image as its alt text.
      final plain = span.style.contains(MD$Style.image)
          ? MD$Span(
              start: span.start,
              end: span.end,
              text: span.text,
              style: span.style.remove(MD$Style.image),
            )
          : span;
      children.add(paragraphFromMarkdownSpans(spans: [plain], theme: theme));
      _lengths.add((painter: span.text.length, model: span.text.length));
    }
    painter = TextPainter(
      text: TextSpan(style: theme.textStyle, children: children),
      textDirection: theme.textDirection,
      textScaler: theme.textScaler,
      maxLines: 1,
    )..setPlaceholderDimensions(placeholders);
    painter.layout();
    ellipsisPainter = TextPainter(
      text: TextSpan(
        text: ChatListPreviewMarkdown.ellipsis,
        style: theme.textStyle,
      ),
      textDirection: theme.textDirection,
      textScaler: theme.textScaler,
    )..layout();
  }

  final List<MD$Span> spans;
  final MarkdownThemeData theme;
  late final TextPainter painter;
  late final TextPainter ellipsisPainter;
  final List<({int painter, int model})> _lengths = [];

  double get ellipsisWidth => ellipsisPainter.width;

  // The font's height, as the engine probes it for an embed: the face, not
  // the line height.
  static double _embedSide(MarkdownThemeData theme) {
    final style = theme.textStyle;
    final probe = TextPainter(
      text: TextSpan(
        text: 'x',
        style: TextStyle(
          fontFamily: style.fontFamily,
          fontFamilyFallback: style.fontFamilyFallback,
          fontSize: style.fontSize,
          fontWeight: style.fontWeight,
          fontStyle: style.fontStyle,
        ),
      ),
      textDirection: theme.textDirection,
      textScaler: theme.textScaler,
    )..layout();
    final line = probe.computeLineMetrics().first;
    probe.dispose();
    return ChatListPreviewMarkdown.embedPerLine * (line.ascent + line.descent);
  }

  // How far from the line's start the caret at [offset] is.
  double _advanceOf(int offset) {
    final x = painter
        .getOffsetForCaret(TextPosition(offset: offset), Rect.zero)
        .dx;
    return theme.textDirection == TextDirection.rtl ? painter.width - x : x;
  }

  /// The last caret offset at most [room] from the line's start.
  int lastOffsetWithin(double room) {
    final x = theme.textDirection == TextDirection.rtl
        ? painter.width - room
        : room;
    var offset = painter
        .getPositionForOffset(Offset(x, painter.height / 2))
        .offset;
    while (offset > 0 && _advanceOf(offset) > room + 0.5) {
      offset = painter.getOffsetBefore(offset) ?? 0;
    }
    return offset;
  }

  /// The text offset of the painter's [offset]: an embed is one unit in the
  /// painter and its alt text's length in the spans.
  int modelOffsetOf(int offset) {
    var painterAt = 0;
    var modelAt = 0;
    for (final length in _lengths) {
      if (offset < painterAt + length.painter) {
        // Inside an embed's one unit: before it.
        return length.painter == length.model
            ? modelAt + (offset - painterAt)
            : modelAt;
      }
      painterAt += length.painter;
      modelAt += length.model;
    }
    return modelAt;
  }

  void dispose() {
    painter.dispose();
    ellipsisPainter.dispose();
  }
}
