import 'dart:ui' show ImageFilter;

import 'package:chat_ui/src/chat_list/chat_list_marks.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview_line.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' as model;
import 'package:flutter/widgets.dart';

/// The spans that draw a [ChatListPreviewLine] in a row's preview text.
///
/// | Part | Drawn |
/// | --- | --- |
/// | prefix | "Draft: " in the draft colour, "Name: " in the sender colour, the colon included |
/// | thumbs | 18 × 18, corners 2, 2 apart, 5 before the words; blurred under a spoiler, a play glyph over what plays |
/// | body | its inline styles (bold, italic, underline, strike; code reads as plain words, in the line's face), spoilers masked by a block of the line's colour, inline emoji drawn through the content scope at the line's size (their alt text without a scope); links, mentions and hashtags read as plain words; a media name or a service line in the media colour |
///
/// Pictures and inline emoji draw through `ContentAssetView` on the
/// nearest `ContentAssetProvider`'s scope, so they follow its clock (paused
/// while the list scrolls, see `ChatListView`).
abstract final class ChatListPreviewSpans {
  /// The thumbs' side.
  static const double thumbSize = 18;

  /// The thumbs' corner radius.
  static const double thumbRadius = 2;

  /// The gap between two thumbs.
  static const double thumbGap = 2;

  /// The gap after the last thumb.
  static const double thumbEnd = 5;

  /// The spans of [line] at [fontSize] in [tokens]' colours.
  static InlineSpan of(
    BuildContext context,
    ChatListPreviewLine line, {
    required ChatListTokens tokens,
    required double fontSize,
  }) {
    final scope = ContentAssetProvider.maybeOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final prefixColor = switch (line.prefixKind) {
      ChatListPrefixKind.draft => tokens.draft,
      _ => tokens.senderPrefix,
    };
    return TextSpan(
      children: [
        if (line.prefix case final prefix?)
          TextSpan(
            text: '$prefix: ',
            style: TextStyle(color: prefixColor),
          ),
        for (final (index, thumb) in line.thumbs.indexed)
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                end: index == line.thumbs.length - 1 ? thumbEnd : thumbGap,
              ),
              child: _Thumb(
                thumb: thumb,
                scope: scope,
                ratio: ratio,
                placeholder: tokens.preview.withAlpha(40),
              ),
            ),
          ),
        ..._body(
          line.body,
          color: line.media ? tokens.mediaText : null,
          spoiler: tokens.preview,
          scope: scope,
          ratio: ratio,
          fontSize: fontSize,
        ),
      ],
    );
  }

  static List<InlineSpan> _body(
    model.RichText body, {
    required Color? color,
    required Color spoiler,
    required ContentAssetScope? scope,
    required double ratio,
    required double fontSize,
  }) {
    final plain = body.plain;
    // Every boundary an entity starts or ends at.
    final cuts = <int>{0, plain.length};
    for (final entity in body.entities) {
      cuts
        ..add(entity.offset)
        ..add(entity.end);
    }
    final points = cuts.toList()..sort();
    final spans = <InlineSpan>[];
    for (var i = 0; i + 1 < points.length; i++) {
      final start = points[i];
      final end = points[i + 1];
      if (end <= start) continue;
      final over = [
        for (final entity in body.entities)
          if (entity.offset <= start && entity.end >= end) entity.kind,
      ];
      final embed = over.whereType<model.EntityKind$InlineContent>();
      if ((embed.firstOrNull, scope) case (final embed?, final scope?)) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: ContentAssetView(
              content: embed.key,
              scope: scope,
              preset: ContentAssetPresets.inlineFontSize(
                fontSize: fontSize,
                devicePixelRatio: ratio,
              ),
            ),
          ),
        );
        continue;
      }
      var style = TextStyle(color: color);
      for (final kind in over) {
        style = switch (kind) {
          model.EntityKind$Style(style: model.EntityStyle.bold) =>
            style.copyWith(fontWeight: FontWeight.w600),
          model.EntityKind$Style(style: model.EntityStyle.italic) =>
            style.copyWith(fontStyle: FontStyle.italic),
          model.EntityKind$Style(style: model.EntityStyle.underline) =>
            style.copyWith(
              decoration: TextDecoration.combine([
                ?style.decoration,
                TextDecoration.underline,
              ]),
            ),
          model.EntityKind$Style(style: model.EntityStyle.strike) =>
            style.copyWith(
              decoration: TextDecoration.combine([
                ?style.decoration,
                TextDecoration.lineThrough,
              ]),
            ),
          // The words hide under a block of the line's colour: a row never
          // reveals a spoiler, the chat does.
          model.EntityKind$Style(style: model.EntityStyle.spoiler) =>
            style.copyWith(
              color: const Color(0x00000000),
              background: Paint()..color = spoiler.withAlpha(56),
            ),
          _ => style,
        };
      }
      spans.add(TextSpan(text: plain.substring(start, end), style: style));
    }
    return spans;
  }
}

/// The check a selected row shows over its avatar's corner.
class ChatListSelectedCheck extends StatelessWidget {
  /// [child] with the check while [selected].
  const ChatListSelectedCheck({
    required this.selected,
    required this.child,
    super.key,
  });

  /// Whether the check shows.
  final bool selected;

  /// The avatar.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: child),
        // Built only while selected, so a row's marks are its own.
        if (selected)
          PositionedDirectional(
            end: -2,
            bottom: -2,
            width: 22,
            height: 22,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tokens.badge,
                  border: Border.all(color: tokens.background, width: 2),
                ),
                child: Center(
                  child: ChatListMark(
                    ChatListMarkKind.sent,
                    color: tokens.onBadge,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// One thumb: the picture, rounded, blurred under a spoiler, a play glyph
// over what plays.
class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.thumb,
    required this.scope,
    required this.ratio,
    required this.placeholder,
  });

  final model.MessagePreviewThumb thumb;
  final ContentAssetScope? scope;
  final double ratio;
  final Color placeholder;

  @override
  Widget build(BuildContext context) {
    const side = ChatListPreviewSpans.thumbSize;
    var picture = switch (scope) {
      final scope? => ContentAssetView(
        content: thumb.content,
        scope: scope,
        preset: ContentAssetPresets.messagePicture(
          size: const Size.square(side),
          devicePixelRatio: ratio,
        ),
      ),
      null => ColoredBox(color: placeholder),
    };
    if (thumb.spoiler) {
      picture = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
        child: picture,
      );
    }
    return SizedBox.square(
      dimension: side,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ChatListPreviewSpans.thumbRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            picture,
            if (thumb.plays)
              const Center(
                child: CustomPaint(size: Size(7, 8), painter: _PlayGlyph()),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlayGlyph extends CustomPainter {
  const _PlayGlyph();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_PlayGlyph oldDelegate) => false;
}
