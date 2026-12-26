import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chat_ui/src/record/skin/record_frames.dart';
import 'package:chat_ui/src/record/skin/record_live_wave.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// What the stock painters over the button have in common: they repaint with
/// the skin, around the middle of the composer's button in the middle of
/// their box.
abstract base class RecordPainter extends CustomPainter {
  /// A painter of [skin].
  RecordPainter({
    required this.skin,
    required this.tokens,
    required this.icons,
    required this.isMirrored,
  }) : super(repaint: skin);

  /// What is drawn.
  final ChatRecordSkin skin;

  /// The colours.
  final RecordTokens tokens;

  /// The glyphs.
  final ChromeIconRegistry icons;

  /// Whether the row runs from right to left.
  final bool isMirrored;

  /// The way along the row as the way across the screen.
  double along(double x) => isMirrored ? -x : x;

  /// Draws the glyph [id] of [size] around [centre].
  void drawIcon(
    Canvas canvas,
    ChromeIconId id,
    Offset centre, {
    required double size,
    required Color color,
    double scale = 1,
  }) {
    if (scale <= 0 || color.a <= 0) return;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..scale(scale)
      ..translate(-size / 2, -size / 2);
    icons.painterFor(id).draw(canvas, Size.square(size), color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(RecordPainter oldDelegate) =>
      oldDelegate.runtimeType != runtimeType ||
      !identical(oldDelegate.skin, skin) ||
      oldDelegate.tokens != tokens ||
      !identical(oldDelegate.icons, icons) ||
      oldDelegate.isMirrored != isMirrored;
}

/// Draws the button of a recording: its waves, the circle and the glyph.
final class RecordCirclePainter extends RecordPainter {
  /// A painter of [skin]'s circle.
  RecordCirclePainter({
    required super.skin,
    required super.tokens,
    required super.icons,
    required super.isMirrored,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final moment = skin.moment;
    // Paused, the drop has the circle; sent, the flight.
    if (!moment.isShown ||
        !skin.style.hasCircle ||
        moment.isFlying ||
        skin.drop != null) {
      return;
    }
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    paintCircle(canvas, RecordCircleFrame.at(moment, skin.style), moment);
    canvas.restore();
  }

  /// Draws [frame] around the origin.
  void paintCircle(
    Canvas canvas,
    RecordCircleFrame frame,
    RecordMoment moment,
  ) {
    if (frame.radius <= 0 || frame.alpha <= 0) return;
    final spec = skin.style.circle;
    final color = frame.isOutside ? tokens.buttonOutside : tokens.button;
    final centre = Offset(along(frame.centre.dx), frame.centre.dy);
    if (frame.waveScale > 0) {
      for (final wave in skin.waves) {
        canvas
          ..save()
          ..translate(centre.dx, centre.dy)
          ..scale(frame.waveScale * wave.scale)
          ..drawPath(
            wave.path(),
            Paint()..color = color.withValues(alpha: color.a * wave.spec.alpha),
          )
          ..restore();
      }
    }
    canvas.drawCircle(
      centre,
      frame.radius,
      Paint()..color = color.withValues(alpha: color.a * frame.alpha),
    );
    Color glyph(double alpha) => tokens.onButton.withValues(
      alpha: tokens.onButton.a * frame.alpha * alpha,
    );
    // On its way in and out the glyph is no larger than its circle.
    final fits = math.min(1, frame.radius / spec.iconSize * 1.4).toDouble();
    drawIcon(
      canvas,
      spec.iconOf(moment.kind),
      centre,
      size: spec.iconSize,
      color: glyph(1 - frame.toSend),
      scale: (1 - frame.toSend) * fits,
    );
    drawIcon(
      canvas,
      spec.sendIcon,
      centre,
      size: spec.iconSize,
      color: glyph(frame.toSend),
      scale: frame.toSend * frame.sendScale * fits,
    );
  }
}

/// Draws the circle of a sent recording on its way into its row.
final class RecordFlightPainter extends RecordPainter {
  /// A painter of [skin]'s flight.
  RecordFlightPainter({
    required super.skin,
    required super.tokens,
    required super.icons,
    required super.isMirrored,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final frame = skin.flightFrame;
    final from = skin.flightFrom;
    if (frame == null || from == null) return;
    final color = Color.lerp(
      tokens.button,
      skin.landingColor ?? tokens.button,
      frame.arrived,
    )!;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    if (frame.waves > 0) {
      for (final wave in skin.waves) {
        canvas
          ..save()
          ..translate(frame.centre.dx, frame.centre.dy)
          ..scale(frame.waves * from.waveScale * wave.scale)
          ..drawPath(
            wave.path(),
            Paint()..color = color.withValues(alpha: color.a * wave.spec.alpha),
          )
          ..restore();
      }
    }
    canvas.drawCircle(frame.centre, frame.radius, Paint()..color = color);
    // The glyph stays where the button is.
    final spec = skin.style.circle;
    final isSend = from.toSend >= 0.5;
    drawIcon(
      canvas,
      isSend ? spec.sendIcon : spec.iconOf(skin.moment.kind),
      Offset(along(from.centre.dx), from.centre.dy),
      size: spec.iconSize,
      color: tokens.onButton.withValues(alpha: tokens.onButton.a * frame.glyph),
      scale: isSend ? from.sendScale : 1,
    );
    canvas.restore();
  }
}

/// Draws the lock over the button.
final class RecordLockPainter extends RecordPainter {
  /// A painter of [skin]'s lock, [spec].
  RecordLockPainter({
    required super.skin,
    required this.spec,
    required super.tokens,
    required super.icons,
    required super.isMirrored,
  });

  /// What the lock is made of.
  final RecordLockSpec spec;

  static const double _shackle = 8;
  static const double _shackleStroke = 1.7;
  static const double _glyphBox = 24;
  static const double _resumeScale = 0.9285;

  @override
  void paint(Canvas canvas, Size size) {
    final moment = skin.lockMoment;
    if (!moment.isShown) return;
    final frame = RecordLockFrame.at(moment, skin.style, spec);
    if (frame.scale <= 0 || frame.alpha <= 0) return;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      // Behind the composer.
      ..clipRect(
        Rect.fromLTRB(-size.width, -size.height, size.width, -spec.floor),
      )
      ..translate(frame.origin.dx, frame.origin.dy)
      ..scale(frame.scale)
      ..translate(-frame.origin.dx, -frame.origin.dy);
    _pill(canvas, frame);
    _glyph(canvas, frame);
    if (frame.paused > 0) {
      drawIcon(
        canvas,
        skin.style.circle.iconOf(moment.kind),
        frame.body.center,
        size: _glyphBox,
        color: _dim(tokens.lockIcon, frame.alpha * frame.paused),
        scale: _resumeScale,
      );
    }
    _chevron(canvas, frame);
    canvas.restore();
  }

  static Color _dim(Color color, double alpha) =>
      color.withValues(alpha: color.a * alpha);

  void _pill(Canvas canvas, RecordLockFrame frame) {
    final pill = RRect.fromRectAndRadius(
      frame.pill,
      Radius.circular(spec.width / 2),
    );
    if (spec.shadowBlur > 0) {
      canvas.drawRRect(
        pill.shift(Offset(0, spec.shadowDrop)),
        Paint()
          ..color = _dim(tokens.lockShadow, frame.alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, spec.shadowBlur / 2),
      );
    }
    canvas.drawRRect(pill, Paint()..color = _dim(tokens.lockFill, frame.alpha));
    if (spec.rim > 0) {
      canvas.drawRRect(
        pill.deflate(spec.rim / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = spec.rim
          ..color = _dim(tokens.lockRim, frame.alpha),
      );
    }
  }

  void _glyph(Canvas canvas, RecordLockFrame frame) {
    final alpha = frame.alpha * (1 - frame.paused);
    if (alpha <= 0) return;
    final g = spec.glyphScale;
    final body = frame.body;
    final middle = body.center;
    // One layer: the parts overlap, and the keyhole is a real hole.
    canvas
      ..saveLayer(
        Rect.fromCircle(center: middle, radius: _glyphBox * g),
        Paint()..color = _dim(tokens.lockIcon, alpha),
      )
      ..translate(0, frame.bodyDrop)
      ..translate(middle.dx, middle.dy)
      ..rotate(frame.turn * math.pi / 180)
      ..translate(-middle.dx, -middle.dy);
    // The layer has the opacity, its parts the colour.
    final solid = tokens.lockIcon.withValues(alpha: 1);
    if (frame.shackleAlpha > 0) {
      final side = _shackle * g;
      final arc = side / 2;
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTRB(
            body.left - side,
            body.top - 4 * side,
            body.right + side,
            frame.morph > 0 ? body.top + 0.5 : body.bottom,
          ),
        )
        ..translate(middle.dx - arc, frame.shackleTop)
        ..translate(side, side)
        ..rotate(frame.shackleTurn * math.pi / 180)
        ..translate(-side, -side)
        ..drawPath(
          Path()
            ..moveTo(0, math.max(arc, frame.shackleLeft))
            ..lineTo(0, arc)
            ..arcTo(Rect.fromLTWH(0, 0, side, side), math.pi, math.pi, false)
            ..lineTo(side, frame.shackleRight),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = _shackleStroke * g
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = solid.withValues(alpha: frame.shackleAlpha),
        )
        ..restore();
    }
    final outer = Radius.circular(frame.outerRadius);
    final inner = Radius.circular(frame.innerRadius);
    final fill = Paint()..color = solid;
    if (frame.gap <= 0) {
      canvas.drawRRect(RRect.fromRectAndRadius(body, outer), fill);
    } else {
      canvas
        ..drawRRect(
          RRect.fromLTRBAndCorners(
            body.left,
            body.top,
            middle.dx - frame.gap,
            body.bottom,
            topLeft: outer,
            bottomLeft: outer,
            topRight: inner,
            bottomRight: inner,
          ),
          fill,
        )
        ..drawRRect(
          RRect.fromLTRBAndCorners(
            middle.dx + frame.gap,
            body.top,
            body.right,
            body.bottom,
            topRight: outer,
            bottomRight: outer,
            topLeft: inner,
            bottomLeft: inner,
          ),
          fill,
        );
    }
    if (frame.keyhole > 0) {
      canvas.drawCircle(
        middle,
        frame.keyhole,
        Paint()..blendMode = BlendMode.clear,
      );
    }
    canvas.restore();
  }

  void _chevron(Canvas canvas, RecordLockFrame frame) {
    if (frame.chevronAlpha <= 0.01) return;
    final Size(:width, :height) = spec.chevron;
    canvas.drawPath(
      Path()
        ..moveTo(-width / 2, frame.chevronY + height)
        ..lineTo(0, frame.chevronY)
        ..lineTo(width / 2, frame.chevronY + height),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = spec.chevronStroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _dim(tokens.hint, frame.alpha * frame.chevronAlpha),
    );
  }

  @override
  bool shouldRepaint(RecordLockPainter oldDelegate) =>
      oldDelegate.spec != spec || super.shouldRepaint(oldDelegate);
}

/// Draws what outlives the row as a recording leaves: the dot of a sent one;
/// of a cancelled one the crumbling button, its grains and the bin; and the
/// grains of a trim line that was thrown away.
final class RecordLeavePainter extends RecordCirclePainter {
  /// A painter of [skin]'s leave.
  RecordLeavePainter({
    required super.skin,
    required super.tokens,
    required super.icons,
    required super.isMirrored,
  });

  // The bin of 24: the lid with its handle, and the body under it.
  static final Path _lid = Path()
    ..moveTo(3, 6)
    ..lineTo(21, 6)
    ..moveTo(8, 6)
    ..lineTo(8, 4)
    ..arcToPoint(const Offset(10, 2), radius: const Radius.circular(2))
    ..lineTo(14, 2)
    ..arcToPoint(const Offset(16, 4), radius: const Radius.circular(2))
    ..lineTo(16, 6);
  static final Path _body = Path()
    ..moveTo(19, 6)
    ..lineTo(19, 20)
    ..arcToPoint(const Offset(17, 22), radius: const Radius.circular(2))
    ..lineTo(7, 22)
    ..arcToPoint(const Offset(5, 20), radius: const Radius.circular(2))
    ..lineTo(5, 6)
    ..moveTo(10, 11)
    ..lineTo(10, 17)
    ..moveTo(14, 11)
    ..lineTo(14, 17);
  static const Offset _hinge = Offset(3, 6);
  static const double _lidTurn = -32;
  static const double _lidRise = 2;
  static const double _binBox = 24;
  static const double _binStroke = 1.8;

  @override
  void paint(Canvas canvas, Size size) {
    if (skin.preview.leaving != null) return _crumbleStrip(canvas, size);
    final moment = skin.moment;
    final motion = skin.style.motion;
    final place = skin.dotPlace;
    if (_outlivesRow(moment.leaving) && place != null) {
      RecordDotPainter.paintDot(
        canvas,
        size.center(Offset(along(place.dx), place.dy)),
        RecordRowFrame.at(moment, skin.style),
        tokens.dot,
      );
    }
    if (moment.leaving != RecordLeaving.cancelled ||
        motion.cancel == RecordCancelForm.shrink) {
      return;
    }
    final bin = RecordBinFrame.at(
      moment.leftFor,
      skin.style,
      skin.binTimes,
      dotRadius: skin.cancelledDot,
    );
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    _crumble(canvas, moment, bin);
    if (place != null) {
      canvas.translate(along(place.dx), place.dy);
      if (isMirrored) canvas.scale(-1, 1);
      _bin(canvas, bin);
    }
    canvas.restore();
  }

  /// The grains of a trim line, and the bin they go into.
  void _crumbleStrip(Canvas canvas, Size size) {
    final dust = skin.dust;
    final place = skin.binPlace;
    final preview = skin.preview;
    if (dust == null ||
        place == null ||
        preview.leaving != RecordLeaving.cancelled) {
      return;
    }
    final bin = RecordBinFrame.at(
      preview.leftFor,
      skin.style,
      skin.binTimes,
      dotRadius: 0,
      isThere: true,
    );
    final mouth = RecordBinFrame.mouthShift(bin.lean);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    dust.paint(
      canvas,
      preview.leftFor,
      color: tokens.preview.track,
      sparkle: tokens.sparkle,
      mouth: Offset(along(mouth.dx), mouth.dy),
    );
    canvas.translate(along(place.dx), place.dy);
    if (isMirrored) canvas.scale(-1, 1);
    _bin(canvas, bin);
    canvas.restore();
  }

  void _crumble(Canvas canvas, RecordMoment moment, RecordBinFrame bin) {
    final dust = skin.dust;
    final circle = skin.cancelledCircle;
    if (dust == null || circle == null) return;
    final rest = dust.buttonAt(moment.leftFor);
    if (rest.alpha > 0) {
      final x = along(dust.centre.dx);
      final front = x + along(rest.from);
      final far = x + along(dust.reach);
      final box = Rect.fromLTRB(
        math.min(front, far),
        dust.centre.dy - dust.reach,
        math.max(front, far),
        dust.centre.dy + dust.reach,
      );
      canvas
        ..save()
        ..translate(along(rest.shift), 0)
        ..clipRect(box)
        ..saveLayer(box, Paint()..color = Color.fromRGBO(0, 0, 0, rest.alpha));
      paintCircle(canvas, circle, moment);
      canvas
        ..restore()
        ..restore();
    }
    canvas.save();
    if (isMirrored) canvas.scale(-1, 1);
    dust.paint(
      canvas,
      moment.leftFor,
      color: tokens.button,
      sparkle: tokens.sparkle,
      mouth: RecordBinFrame.mouthShift(bin.lean),
    );
    canvas.restore();
  }

  void _bin(Canvas canvas, RecordBinFrame frame) {
    if (frame.dotAlpha > 0 && frame.dotRadius > 0) {
      final color = Color.lerp(tokens.dot, tokens.bin, frame.dotDrain)!;
      canvas.drawCircle(
        Offset(0, frame.dotY),
        frame.dotRadius,
        Paint()..color = color.withValues(alpha: color.a * frame.dotAlpha),
      );
    }
    if (frame.alpha <= 0) return;
    const foot = RecordBinFrame.foot;
    canvas
      ..save()
      ..scale(frame.outScale)
      ..rotate(frame.outTurn * math.pi / 180)
      ..translate(0, foot)
      ..rotate(frame.lean * math.pi / 180)
      ..translate(0, 2 - foot)
      ..scale(frame.scale)
      ..translate(0, -2)
      // One layer: the lid lies on the body.
      ..saveLayer(
        Rect.fromCircle(center: Offset.zero, radius: _binBox),
        Paint()
          ..color = tokens.bin.withValues(alpha: tokens.bin.a * frame.alpha),
      )
      ..translate(-_binBox / 2, -_binBox / 2);
    final stroke = Paint()
      ..color = tokens.bin.withValues(alpha: 1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = _binStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(_body, stroke)
      ..translate(_hinge.dx, _hinge.dy - _lidRise * frame.lid)
      ..rotate(_lidTurn * frame.lid * math.pi / 180)
      ..translate(-_hinge.dx, -_hinge.dy)
      ..drawPath(_lid, stroke)
      ..restore()
      ..restore();
  }
}

/// Draws the bars of the voice of a recording that runs in a bar.
final class RecordLiveWavePainter extends CustomPainter {
  /// A painter of [skin]'s bars.
  RecordLiveWavePainter({
    required this.skin,
    required this.spec,
    required this.color,
  }) : super(repaint: skin);

  /// What is drawn.
  final ChatRecordSkin skin;

  /// The measures of the bars.
  final RecordLiveWaveSpec spec;

  /// Their colour.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    spec.barsIn(size, skin.bars).forEach(path.addRRect);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(RecordLiveWavePainter oldDelegate) =>
      !identical(oldDelegate.skin, skin) ||
      oldDelegate.spec != spec ||
      oldDelegate.color != color;
}

/// Whether the dot of a recording that left goes on after its row.
bool _outlivesRow(RecordLeaving? leaving) =>
    leaving == RecordLeaving.sent || leaving == RecordLeaving.takenBack;

/// Draws the dot beside the time, in the middle of its box.
final class RecordDotPainter extends CustomPainter {
  /// A painter of [skin]'s dot.
  RecordDotPainter({required this.skin, required this.color})
    : super(repaint: skin);

  /// What is drawn.
  final ChatRecordSkin skin;

  /// The dot's colour.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final moment = skin.moment;
    // A dot that outlives the row is the leave painter's.
    if (!moment.isShown || _outlivesRow(moment.leaving)) return;
    RecordDotPainter.paintDot(
      canvas,
      size.center(Offset.zero),
      RecordRowFrame.at(moment, skin.style),
      color,
    );
  }

  /// Draws the dot of [frame] around [centre] in [color].
  static void paintDot(
    Canvas canvas,
    Offset centre,
    RecordRowFrame frame,
    Color color,
  ) {
    if (frame.dotRadius <= 0) return;
    if (frame.glowAlpha > 0) {
      canvas.drawCircle(
        centre,
        frame.glowRadius,
        Paint()..color = color.withValues(alpha: color.a * frame.glowAlpha),
      );
    }
    canvas.drawCircle(
      centre,
      frame.dotRadius,
      Paint()..color = color.withValues(alpha: color.a * frame.dotAlpha),
    );
  }

  @override
  bool shouldRepaint(RecordDotPainter oldDelegate) =>
      !identical(oldDelegate.skin, skin) || oldDelegate.color != color;
}
