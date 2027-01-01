import 'dart:math' as math;

import 'package:chat_ui/src/speech_settings/skin/speech_settings_slots.dart';
import 'package:chat_ui/src/speech_settings/speech_language_row.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The control at the end of a language's row: it fetches the model, stops
/// that, goes on, and shows how far it is in a ring.
///
/// It is its own button for a press and for assistive technology; the rest of
/// the row chooses the language.
class SpeechLanguageControl extends StatelessWidget {
  /// The control of [row].
  const SpeechLanguageControl({
    required this.view,
    required this.row,
    super.key,
  });

  /// What it is of.
  final SpeechSettingsView view;

  /// The language.
  final SpeechLanguageRow row;

  /// Whether a row in [status] with [action] has one.
  static bool isShownFor(SpeechLanguageRow row) =>
      row.action != null || _ringOf(row.status) != null;

  // How much of the ring is drawn: null for no ring, a negative share for one
  // that turns.
  static double? _ringOf(SpeechLanguageStatus status) => switch (status) {
    SpeechLanguageStatus$Waiting() || SpeechLanguageStatus$Unpacking() => -1,
    SpeechLanguageStatus$Downloading(:final download) ||
    SpeechLanguageStatus$Paused(:final download) => download.share,
    SpeechLanguageStatus$Absent() ||
    SpeechLanguageStatus$Failed() ||
    SpeechLanguageStatus$Ready() ||
    SpeechLanguageStatus$Outdated() => null,
  };

  static String _labelOf(SpeechStrings strings, SpeechLanguageAction action) =>
      switch (action) {
        SpeechLanguageAction.download => strings.download,
        SpeechLanguageAction.pause => strings.pause,
        SpeechLanguageAction.resume => strings.resume,
        SpeechLanguageAction.update => strings.update,
        SpeechLanguageAction.retry => strings.retry,
      };

  @override
  Widget build(BuildContext context) {
    final SpeechSettingsView(:style, :colors) = view;
    final action = row.action;
    final ring = _ringOf(row.status);
    final icon = action == null ? null : style.actionIcons[action];
    final face = SizedBox.square(
      dimension: style.control,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (ring != null)
            ring < 0
                ? ChromeSpinner(
                    extent: style.ring,
                    strokeWidth: style.ringStroke,
                    inset: style.ringStroke / 2,
                    color: colors.accent,
                  )
                : TweenAnimationBuilder<double>(
                    tween: Tween(end: ring),
                    duration: ChromeMotionScope.of(
                      context,
                    ).speed.scale(style.change),
                    builder: (context, share, _) => CustomPaint(
                      size: Size.square(style.ring),
                      painter: _RingPainter(
                        share: share,
                        stroke: style.ringStroke,
                        color: colors.accent,
                        rest: colors.idle.withValues(alpha: style.ringRest),
                      ),
                    ),
                  ),
          if (icon != null)
            ChromeIcon(
              icon,
              size: ring == null ? style.controlGlyph : style.ringGlyph,
              color: colors.accent,
            ),
        ],
      ),
    );
    if (action == null) return ExcludeSemantics(child: face);
    return Semantics(
      container: true,
      button: true,
      label: _labelOf(ChromeStringsScope.speechOf(context), action),
      child: ChromeInk(
        color: colors.press,
        hoverColor: colors.hover,
        circleRadius: style.control / 2,
        onTap: () => view.settings.act(row.language),
        child: face,
      ),
    );
  }
}

final class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.share,
    required this.stroke,
    required this.color,
    required this.rest,
  });

  // A download that has begun is seen, however little of it is here.
  static const double _least = 0.04;

  final double share;
  final double stroke;
  final Color color;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).deflate(stroke / 2);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawOval(box, pen..color = rest)
      ..drawArc(
        box,
        -math.pi / 2,
        math.pi * 2 * math.max(share, _least),
        false,
        pen..color = color,
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.share != share ||
      old.stroke != stroke ||
      old.color != color ||
      old.rest != rest;
}
