import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chat_ui/src/record/skin/record_frames.dart';
import 'package:chat_ui/src/record/skin/record_painters.dart';
import 'package:chat_ui/src/record/skin/record_preview_frames.dart';
import 'package:chat_ui/src/record/skin/record_preview_style.dart';
import 'package:flutter/widgets.dart';

/// Draws a paused recording's circle on its way into the send button, and the
/// trim line as it flows out of it, until the two part.
final class RecordDropPainter extends RecordPainter {
  /// A painter of [skin]'s drop.
  RecordDropPainter({
    required super.skin,
    required super.tokens,
    required super.icons,
    required super.isMirrored,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final frame = skin.drop;
    if (frame == null || frame.circleAlpha <= 0) return;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    // Only shapes are mirrored, never a glyph.
    canvas.save();
    if (isMirrored) canvas.scale(-1, 1);
    // The two and their neck have one colour, which turns into the line's.
    final color = Color.lerp(
      tokens.button,
      tokens.preview.track,
      frame.toSend,
    )!;
    if (!frame.isApart) {
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            frame.pill,
            Radius.circular(frame.pill.height / 2),
          ),
          Paint()..color = color,
        )
        ..drawPath(frame.neck(), Paint()..color = color);
    }
    canvas
      ..drawCircle(
        frame.centre,
        frame.radius,
        Paint()..color = color.withValues(alpha: color.a * frame.circleAlpha),
      )
      ..restore();
    final spec = skin.style.circle;
    final large =
        ((frame.radius - spec.sendIconRest) /
                math.max(1, spec.radius - spec.sendIconRest))
            .clamp(0.0, 1.0);
    drawIcon(
      canvas,
      spec.sendIcon,
      Offset(along(frame.centre.dx), frame.centre.dy),
      size: spec.iconSize,
      color: tokens.onButton,
      scale: 1 + spec.sendIconGrowth * large,
    );
    canvas.restore();
  }
}

/// Draws the button over the pause that lets a recording be opened only once.
final class RecordOncePainter extends RecordPainter {
  /// A painter of [skin]'s button, [spec], over the pill [lock].
  RecordOncePainter({
    required super.skin,
    required this.spec,
    required this.lock,
    required super.tokens,
    required super.icons,
    required super.isMirrored,
  });

  /// What it is made of.
  final RecordOnceSpec spec;

  /// The pill it stands on.
  final RecordLockSpec lock;

  @override
  void paint(Canvas canvas, Size size) {
    if (!skin.offersOnce) return;
    final under = RecordLockFrame.at(skin.onceMoment, skin.style, lock);
    // It comes as the lock becomes the pause.
    final shown = under.morph.clamp(0.0, 1.0);
    final alpha = under.alpha * shown;
    if (alpha <= 0 || under.scale <= 0) return;
    final box = spec.rectOver(under.pill);
    final frame = RecordOnceFrame.at(skin.onceFor, spec, isOn: skin.isOnce);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..translate(box.center.dx, box.center.dy)
      ..scale(under.scale * shown);
    final radius = spec.size / 2;
    if (lock.shadowBlur > 0) {
      canvas.drawCircle(
        Offset(0, lock.shadowDrop),
        radius,
        Paint()
          ..color = _dim(tokens.lockShadow, alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, lock.shadowBlur / 2),
      );
    }
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()..color = _dim(tokens.lockFill, alpha),
    );
    if (lock.rim > 0) {
      canvas.drawCircle(
        Offset.zero,
        radius - lock.rim / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = lock.rim
          ..color = _dim(tokens.lockRim, alpha),
      );
    }
    if (frame.ringAlpha > 0) {
      canvas
        ..save()
        ..rotate(frame.ringTurn * math.pi / 180);
      drawIcon(
        canvas,
        spec.icon,
        Offset.zero,
        size: spec.iconSize,
        color: _dim(tokens.lockIcon, alpha * frame.ringAlpha),
        scale: frame.ring,
      );
      canvas.restore();
    }
    if (frame.discAlpha > 0) {
      canvas.drawCircle(
        Offset.zero,
        spec.disc * frame.disc,
        Paint()..color = _dim(tokens.preview.once, alpha * frame.discAlpha),
      );
      drawIcon(
        canvas,
        spec.icon,
        Offset.zero,
        size: spec.iconSize * spec.iconSizeOn,
        color: _dim(tokens.preview.onOnce, alpha * frame.discAlpha),
        scale: frame.disc,
      );
    }
    if (frame.grains > 0) {
      final paint = Paint()
        ..color = _dim(tokens.preview.once, alpha * frame.grains);
      for (var i = 0; i < spec.grainCount; i++) {
        canvas.drawCircle(
          RecordOnceFrame.grainEnd(spec, i) * frame.grainWay,
          1,
          paint,
        );
      }
    }
    canvas.restore();
  }

  static Color _dim(Color color, double alpha) =>
      color.withValues(alpha: color.a * alpha.clamp(0.0, 1.0));

  @override
  bool shouldRepaint(RecordOncePainter oldDelegate) =>
      oldDelegate.spec != spec ||
      oldDelegate.lock != lock ||
      super.shouldRepaint(oldDelegate);
}
