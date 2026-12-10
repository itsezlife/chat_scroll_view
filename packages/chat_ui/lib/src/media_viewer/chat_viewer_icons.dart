import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The chat viewer's own glyphs that the stock chrome icons do not have,
/// drawn as stroke glyphs in the icon theme's colour and size: the video's
/// loop and the message a picture is in.
enum ChatViewerGlyph {
  /// Two arrows chasing each other round: the video plays over and over.
  loop(
    ChromeStrokeGlyph.pathData(
      'M17 2L21 6L17 10M3 11L3 10C3 7.791 4.791 6 7 6L21 6 '
      'M7 22L3 18L7 14M21 13L21 14C21 16.209 19.209 18 17 18L3 18',
    ),
  ),

  /// A speech bubble: the message in the chat.
  message(
    ChromeStrokeGlyph.pathData(
      'M21 15C21 16.105 20.105 17 19 17L7 17L3 21L3 5C3 3.895 3.895 3 5 3 '
      'L19 3C20.105 3 21 3.895 21 5Z',
    ),
  );

  const ChatViewerGlyph(this.glyph);

  /// The strokes.
  final ChromeStrokeGlyph glyph;

  /// The glyph as an icon widget: the icon theme's size and colour.
  Widget get icon => _GlyphIcon(glyph);
}

class _GlyphIcon extends StatelessWidget {
  const _GlyphIcon(this.glyph);

  final ChromeStrokeGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(theme.size ?? 24),
        painter: _GlyphPainter(glyph, theme.color ?? const Color(0xFF000000)),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final ChromeStrokeGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => glyph.paint(canvas, size, color);

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}

/// The video settings button's icon: the settings glyph with the speed
/// playing in a small badge on its top end corner ("1.5x"), none at normal
/// speed.
///
/// The badge is a pill of the icon's colour with the speed in the bar's
/// dark ink, cut out of the glyph by a hairline ring so it reads apart from
/// it. A new speed rolls in ([ChromeRollingSplit.characters] under
/// [ChromeRollingMotion.quick], a newer speed ending the playing roll),
/// the pill's width following the words; the
/// badge fades in as a speed other than normal comes and out as normal
/// speed comes back.
class ChatViewerSettingsIcon extends StatefulWidget {
  /// The icon at [speed].
  const ChatViewerSettingsIcon({required this.speed, super.key});

  /// The speed playing.
  final double speed;

  /// The badge's height.
  static const double badgeHeight = 10;

  /// The badge's corner radius.
  static const double badgeRadius = 3;

  /// The room the badge's pill leaves around its words, both sides
  /// together.
  static const double badgePadding = 5;

  /// The ring cut out of the glyph around the badge.
  static const double badgeRing = 1;

  /// The size of the badge's words.
  static const double badgeFontSize = 7;

  /// The badge's words at [speed]: none at normal speed, else the speed as
  /// a menu's speed slider writes it ("1.5x").
  static String badgeOf(double speed) =>
      (speed - 1).abs() < 0.001 ? '' : ChromeMenuSpeed.format(speed);

  @override
  State<ChatViewerSettingsIcon> createState() => _ChatViewerSettingsIconState();
}

class _ChatViewerSettingsIconState extends State<ChatViewerSettingsIcon>
    with SingleTickerProviderStateMixin {
  late final ChromeTextRoll _$roll = ChromeTextRoll(
    vsync: this,
    text: ChatViewerSettingsIcon.badgeOf(widget.speed),
    motion: ChromeRollingMotion.quick,
    restart: true,
  );
  ChromeRollingLine? _$line;
  Object? _$lineOf;

  @override
  void didUpdateWidget(ChatViewerSettingsIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _$roll.go(
      ChatViewerSettingsIcon.badgeOf(widget.speed),
      speed: ChromeMotionScope.of(context).speed,
    );
  }

  @override
  void dispose() {
    _$line?.dispose();
    _$roll.dispose();
    super.dispose();
  }

  ChromeRollingLine _lineFor(TextStyle style) {
    final of = (_$roll.from, _$roll.to, style);
    if (_$line case final line? when _$lineOf == of) return line;
    _$line?.dispose();
    _$lineOf = of;
    return _$line = ChromeRollingLine(
      from: _$roll.from,
      to: _$roll.to,
      style: style,
      split: ChromeRollingSplit.characters,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final color = theme.color ?? const Color(0xFFFFFFFF);
    final style = ChromeTypography.of(context).copyWith(
      fontSize: ChatViewerSettingsIcon.badgeFontSize,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF000000),
      height: 1,
    );
    final direction = Directionality.of(context);
    // Its own layer: the ring cuts the glyph, not what is under the button.
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: _$roll,
        builder: (context, child) => CustomPaint(
          foregroundPainter: _BadgePainter(
            line: _lineFor(style),
            t: _$roll.value,
            progress: _$roll.progress,
            fill: color,
            rtl: direction == TextDirection.rtl,
          ),
          child: child,
        ),
        child: const ChromeIcon(ChromeIconId.settings),
      ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  const _BadgePainter({
    required this.line,
    required this.t,
    required this.progress,
    required this.fill,
    required this.rtl,
  });

  final ChromeRollingLine line;
  final double t;
  final double progress;
  final Color fill;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    // How much badge shows: it fades in from no words and out to none.
    final shown = switch ((line.fromWidth == 0, line.toWidth == 0)) {
      (true, true) => 0.0,
      (true, false) => t,
      (false, true) => 1 - t,
      (false, false) => 1.0,
    };
    if (shown <= 0) return;
    final words = line.sizeAt(t).width;
    final width = ChatViewerSettingsIcon.badgePadding + words;
    // The badge's end edge a little past the glyph's end, its middle near
    // the glyph's top: where the glyph's box would end and its top fifth
    // sit if it had a 6 margin round it.
    final box = size.width + 12;
    final end = 0.98 * box - 6;
    final middle = 0.18 * (size.height + 12) - 6;
    final right = rtl ? size.width - end + width : end;
    final pill = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        right - width,
        middle - ChatViewerSettingsIcon.badgeHeight / 2,
        right,
        middle + ChatViewerSettingsIcon.badgeHeight / 2,
      ),
      const Radius.circular(ChatViewerSettingsIcon.badgeRadius),
    );
    final alpha = (shown * 255).round();
    canvas
      ..drawRRect(
        pill,
        Paint()
          ..blendMode = BlendMode.dstOut
          ..color = Color.fromARGB(alpha, 0, 0, 0),
      )
      ..saveLayer(
        pill.outerRect.inflate(2),
        Paint()..color = Color.fromARGB(alpha, 0, 0, 0),
      )
      ..drawRRect(
        pill.deflate(ChatViewerSettingsIcon.badgeRing),
        Paint()..color = fill,
      );
    line.paint(
      canvas,
      Offset(
            pill.right - ChatViewerSettingsIcon.badgePadding / 2 - words,
            pill.center.dy - line.height / 2,
          ) &
          line.sizeAt(t),
      progress,
      motion: ChromeRollingMotion.quick,
      align: ChromeRollingAlign.right,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BadgePainter oldDelegate) =>
      !identical(oldDelegate.line, line) ||
      oldDelegate.t != t ||
      oldDelegate.progress != progress ||
      oldDelegate.fill != fill ||
      oldDelegate.rtl != rtl;
}
