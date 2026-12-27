import 'dart:math' as math;

import 'package:flutter/rendering.dart';

/// A render box inside a message's content that says itself where its last
/// line ends, for the meta to pack after (a row of chips under the text).
///
/// The layout reads it in place of the glyphs of the paragraphs under it,
/// which need not be laid out by then: one of a fixed size is laid out after
/// the message.
abstract interface class ChatMessageLastLine {
  /// The right edge of the last line in this box's own coordinates, as of
  /// its last layout; null while it has no line, and the meta packs after
  /// what comes before it.
  double? get lastLineEnd;
}

/// Where a message's meta (its time and status) goes after a text: on the
/// text's last line, or on a line of its own under it.
///
/// One rule for every text of a message: its body, and a text its media opens
/// under a row.
abstract final class ChatMetaPacking {
  /// Whether a meta [meta] wide stands on the last line, which ends at
  /// [lineEnd], with [spacing] between them, in a text [available] wide.
  static bool fitsLastLine({
    required double lineEnd,
    required double spacing,
    required double meta,
    required double available,
  }) => lineEnd + spacing + meta <= available;
}

/// Measured offsets and size for one content + meta layout pass.
///
/// Produced by [ChatMessageBodyLayout.measure] and applied by the slotted
/// render object to size itself and position children.
class ChatMessageBodyLayout {
  /// Creates a measured layout result.
  const ChatMessageBodyLayout({
    required this.size,
    required this.headerOffset,
    required this.contentOffset,
    required this.metaOffset,
  });

  /// Measures last-line packing for a content + meta pair.
  ///
  /// [lastLineWidth] should return the trailing X of the last text line in the
  /// content child's coordinate space (see [lastLineWidthOf]), or the content
  /// width when line metrics are unavailable (dry layout / non-text body).
  ///
  /// Optional [headerSize] contributes to outer width (max with the packed
  /// content/meta cluster) and stacks above content. Inline-vs-wrap still uses
  /// the padded max width from [constraints], not the header width.
  ///
  /// Returns either an **inline** result (meta on the last line, height =
  /// header + content) or a **wrap** result (meta on the next row).
  factory ChatMessageBodyLayout.measure({
    required BoxConstraints constraints,
    required EdgeInsets padding,
    required double spacing,
    required Size contentSize,
    required Size metaSize,
    required double Function() lastLineWidth,
    required bool hasContent,
    required bool hasMeta,
    Size headerSize = Size.zero,
  }) {
    final availableWidth = math.max<double>(
      0,
      constraints.maxWidth - padding.horizontal,
    );
    final headerW = headerSize.width;
    final headerH = headerSize.height;
    final headerOffset = Offset(padding.left, padding.top);
    final contentTop = padding.top + headerH;

    if (!hasContent || contentSize == Size.zero) {
      final clusterW = math.max(headerW, metaSize.width);
      final clusterH = headerH + metaSize.height;
      return ChatMessageBodyLayout(
        size: constraints.constrain(
          Size(padding.horizontal + clusterW, padding.vertical + clusterH),
        ),
        headerOffset: headerOffset,
        contentOffset: Offset(padding.left, contentTop),
        metaOffset: Offset(padding.left, contentTop),
      );
    }

    if (!hasMeta || metaSize == Size.zero) {
      final clusterW = math.max(headerW, contentSize.width);
      return ChatMessageBodyLayout(
        size: constraints.constrain(
          Size(
            padding.horizontal + clusterW,
            padding.vertical + headerH + contentSize.height,
          ),
        ),
        headerOffset: headerOffset,
        contentOffset: Offset(padding.left, contentTop),
        metaOffset: Offset.zero,
      );
    }

    final lineWidth = lastLineWidth();
    final fitsInline = ChatMetaPacking.fitsLastLine(
      lineEnd: lineWidth,
      spacing: spacing,
      meta: metaSize.width,
      available: availableWidth,
    );

    if (fitsInline) {
      final packWidth = math.max(
        contentSize.width,
        lineWidth + spacing + metaSize.width,
      );
      final innerWidth = math.max(headerW, packWidth);
      final size = constraints.constrain(
        Size(
          padding.horizontal + innerWidth,
          padding.vertical + headerH + contentSize.height,
        ),
      );
      return ChatMessageBodyLayout(
        size: size,
        headerOffset: headerOffset,
        contentOffset: Offset(padding.left, contentTop),
        metaOffset: Offset(
          size.width - padding.right - metaSize.width,
          contentTop + contentSize.height - metaSize.height,
        ),
      );
    }

    final innerWidth = math.max(
      headerW,
      math.max(contentSize.width, metaSize.width),
    );
    final size = constraints.constrain(
      Size(
        padding.horizontal + innerWidth,
        padding.vertical + headerH + contentSize.height + metaSize.height,
      ),
    );
    return ChatMessageBodyLayout(
      size: size,
      headerOffset: headerOffset,
      contentOffset: Offset(padding.left, contentTop),
      metaOffset: Offset(
        size.width - padding.right - metaSize.width,
        contentTop + contentSize.height,
      ),
    );
  }

  /// Outer size after applying incoming [BoxConstraints].
  final Size size;

  /// Paint offset for the optional header child, relative to the parent origin.
  final Offset headerOffset;

  /// Paint offset for the content child, relative to the parent origin.
  final Offset contentOffset;

  /// Paint offset for the meta child, relative to the parent origin.
  final Offset metaOffset;

  /// Trailing X of the last text line in [content]'s coordinate space.
  ///
  /// Reads glyph boxes from the last [RenderParagraph] under [content] and
  /// maps the line's right edge through [RenderObject.getTransformTo] so
  /// nested padding still packs against visible glyphs.
  ///
  /// A [ChatMessageLastLine] that comes last says its own.
  ///
  /// Returns [fallback] when there is no paragraph or no boxes (non-text body,
  /// empty text, or before a wet layout). Prefer [content.size.width] as
  /// [fallback] for a conservative wrap bias.
  static double lastLineWidthOf(RenderBox content, {required double fallback}) {
    final RenderParagraph paragraph;
    switch (_findLastLine(content)) {
      case final RenderBox box && ChatMessageLastLine(:final lastLineEnd?):
        return MatrixUtils.transformPoint(
          box.getTransformTo(content),
          Offset(lastLineEnd, 0),
        ).dx;
      case final RenderParagraph last:
        paragraph = last;
      case _:
        return fallback;
    }

    final plainLength = paragraph.text.toPlainText().length;
    if (plainLength == 0) return 0;

    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: plainLength),
    );
    if (boxes.isEmpty) return 0;

    var maxBottom = boxes.first.bottom;
    for (final box in boxes) {
      if (box.bottom > maxBottom) maxBottom = box.bottom;
    }

    double? maxRight;
    for (final box in boxes) {
      if ((box.bottom - maxBottom).abs() > 0.5) continue;
      maxRight = maxRight == null ? box.right : math.max(maxRight, box.right);
    }
    if (maxRight == null) return fallback;

    final transform = paragraph.getTransformTo(content);
    final endInContent = MatrixUtils.transformPoint(
      transform,
      Offset(maxRight, 0),
    );
    return endInContent.dx;
  }
}

/// Depth-first last [RenderParagraph] or [ChatMessageLastLine] under [root],
/// or null if none.
///
/// Lets a [Text] nested under padding / alignment still drive last-line
/// packing for the in-bubble content + meta layout.
RenderObject? _findLastLine(RenderObject root) {
  RenderObject? last;
  void visit(RenderObject node) {
    if (node case ChatMessageLastLine(:final lastLineEnd)) {
      if (lastLineEnd != null) last = node;
      return;
    }
    if (node is RenderParagraph) {
      last = node;
    }
    node.visitChildren(visit);
  }

  visit(root);
  return last;
}
