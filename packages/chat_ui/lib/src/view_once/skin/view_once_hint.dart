import 'dart:math' as math;

import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:chat_ui/src/view_once/view_once_request.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The words at a view-once message, or at the mark of its viewer: that it
/// plays or is seen once, or that it goes once its receiver has opened it. A
/// tap takes them away.
class ViewOnceHint extends StatelessWidget {
  /// The words over a message at [target], in a window [width] wide; under a
  /// mark there with [isBelow].
  const ViewOnceHint({
    required this.target,
    required this.width,
    this.isBelow = false,
    super.key,
  });

  /// Where the message, or the mark, is.
  final Rect target;

  /// Whether they are under it, pointing at its middle.
  final bool isBelow;

  /// How wide the window is.
  final double width;

  /// The words, and the receiver's name in them.
  static (String, String?) wordsOf(BuildContext context, ViewOnceScope once) =>
      (
        textOf(ChromeStringsScope.viewOnceOf(context), once.request),
        once.request.isIncoming ? null : once.request.peerName,
      );

  /// What [strings] say of the item of [request].
  static String textOf(ViewOnceStrings strings, ViewOnceRequest request) {
    final name = request.peerName;
    return switch ((request.kind, isIncoming: request.isIncoming)) {
      (ViewOnceKind.voice, isIncoming: true) => strings.voiceHint,
      (ViewOnceKind.round, isIncoming: true) => strings.roundHint,
      (ViewOnceKind.photo, isIncoming: true) => strings.photoHint,
      (ViewOnceKind.video, isIncoming: true) => strings.videoHint,
      (ViewOnceKind.voice, isIncoming: false) => strings.sentVoiceHint(name),
      (ViewOnceKind.round, isIncoming: false) => strings.sentRoundHint(name),
      (ViewOnceKind.photo, isIncoming: false) => strings.sentPhotoHint(name),
      (ViewOnceKind.video, isIncoming: false) => strings.sentVideoHint(name),
    };
  }

  static TextSpan _spanOf(
    (String, String?) words,
    TextStyle style,
    TextStyle nameStyle,
  ) {
    final (text, name) = words;
    final at = name == null || name.isEmpty ? -1 : text.indexOf(name);
    if (at < 0) return TextSpan(text: text, style: style);
    return TextSpan(
      style: style,
      children: [
        TextSpan(text: text.substring(0, at), style: style),
        TextSpan(text: name, style: style.merge(nameStyle)),
        TextSpan(text: text.substring(at + name!.length), style: style),
      ],
    );
  }

  /// The size of [text] in as many lines as [most] needs, each about as long.
  static Size _balanced(TextPainter text, double most) {
    text.layout(maxWidth: most);
    final height = text.height;
    var low = 0.0;
    var high = text.width;
    for (var i = 0; i < 8; i++) {
      final middle = (low + high) / 2;
      text.layout(maxWidth: middle);
      if (text.height > height || text.width > middle) {
        low = middle;
      } else {
        high = middle;
      }
    }
    text.layout(maxWidth: high.ceilToDouble());
    return Size(high.ceilToDouble(), text.height);
  }

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    final look = once.style.hint;
    final style = ChromeTypography.of(
      context,
    ).copyWith(color: look.color).merge(look.textStyle);
    final span = _spanOf(wordsOf(context, once), style, look.nameStyle);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final gap = once.request.isRound ? look.roundGap : look.gap;
    final align = once.request.isRound ? TextAlign.center : look.textAlign;
    final painter = TextPainter(
      text: span,
      textDirection: direction,
      textScaler: scaler,
      textAlign: align,
    );
    final most = math.min(look.maxWidth, width - look.edge * 2);
    final text = _balanced(painter, most - look.padding.horizontal);
    painter.dispose();
    final box = Size(
      text.width + look.padding.horizontal,
      text.height + look.padding.vertical + look.arrow.height,
    );
    final isCentred = look.isCentred || once.request.isRound || isBelow;
    final isRtl = direction == TextDirection.rtl;
    // Where it points.
    final tip = isCentred
        ? target.center.dx
        : isRtl
        ? target.right - look.arrowAt
        : target.left + look.arrowAt;
    final wanted = isCentred
        ? tip - box.width / 2
        : isRtl
        ? target.right - box.width
        : target.left;
    final left = math.max(
      look.edge,
      math.min(wanted, width - look.edge - box.width),
    );
    final arrow = look.arrow.isEmpty
        ? null
        : ChromeTooltipArrow(
            fromEnd: left + box.width - tip,
            width: look.arrow.width,
            height: look.arrow.height,
            pointsUp: isBelow,
          );
    return Stack(
      children: [
        Positioned(
          left: left,
          top: isBelow ? target.bottom + gap : target.top - gap - box.height,
          width: box.width,
          height: box.height,
          child: ValueListenableBuilder(
            valueListenable: once.controller,
            builder: (context, state, child) {
              final shows = switch (state) {
                ViewOnceState$Shown(:final isHintShown) => isHintShown,
                _ => false,
              };
              return IgnorePointer(
                ignoring: !shows,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: shows ? 1 : 0),
                  duration: ChromeMotionScope.of(
                    context,
                  ).speed.scale(look.show),
                  curve: look.curve,
                  builder: (context, shown, child) => shown == 0
                      ? const SizedBox.shrink()
                      : Opacity(
                          opacity: shown.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale:
                                look.showScale + (1 - look.showScale) * shown,
                            alignment: Alignment(
                              ((tip - left) / box.width * 2 - 1).clamp(
                                -1.0,
                                1.0,
                              ),
                              isBelow ? -1 : 1,
                            ),
                            child: child,
                          ),
                        ),
                  child: child,
                ),
              );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: once.controller.hideHint,
              child: CustomPaint(
                painter: _BoxPainter(look: look, arrow: arrow),
                child: Padding(
                  padding:
                      look.padding +
                      (isBelow
                          ? EdgeInsets.only(top: look.arrow.height)
                          : EdgeInsets.only(bottom: look.arrow.height)),
                  child: Semantics(
                    liveRegion: true,
                    child: Text.rich(
                      span,
                      textAlign: align,
                      textScaler: scaler,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BoxPainter extends CustomPainter {
  const _BoxPainter({required this.look, required this.arrow});

  final ViewOnceHintLook look;
  final ChromeTooltipArrow? arrow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outline =
        // The arrow counts from the right here, whatever the text's side.
        arrow?.outline(
          rect,
          radius: look.radius,
          direction: TextDirection.ltr,
        ) ??
        (Path()..addRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(look.radius)),
        ));
    canvas.drawPath(outline, Paint()..color = look.fill);
  }

  @override
  bool shouldRepaint(_BoxPainter oldDelegate) =>
      oldDelegate.look != look || oldDelegate.arrow != arrow;
}
