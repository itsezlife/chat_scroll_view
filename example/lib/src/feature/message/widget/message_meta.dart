import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/cached_label.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/delivery_mark_motion.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Time (+ optional “edited” + delivery ticks) for the change-transition meta
/// slot. [editedOpacity] is visual only — when [edited] is true the label
/// always occupies layout width so the bubble stays final during morph.
///
/// One render object painting shared, laid-out labels: every row shows a
/// meta, and as a row of labels, spacers and an icon it built about ten
/// elements and hashed three text styles for each row a scroll brought in.
///
/// With a [motion] the status glyph moves between statuses as the
/// platform does (`DeliveryMarkMotion`): the render object repaints on it, so
/// a frame of motion lays nothing out. At rest it paints exactly what it
/// paints without one.
class DemoMessageMeta extends LeafRenderObjectWidget {
  /// Creates the demo meta row.
  const DemoMessageMeta({
    required this.createdAt,
    required this.color,
    required this.delivery,
    required this.edited,
    this.editedOpacity = 1,
    this.motion,
    super.key,
  });

  /// The status motion the glyph follows; null paints the status at rest.
  final DeliveryMarkMotion? motion;

  /// Timestamp for the time label.
  final DateTime createdAt;

  /// Meta color.
  final Color color;

  /// The status of the user's own message, null for another's: a clock
  /// while it is on its way, one check once sent, two once read. A failed
  /// message shows no glyph here: the error badge beside the time is its.
  /// The user's own message keeps the glyph's height whatever the status.
  /// The status is also spoken after the time.
  final DeliveryGlyph? delivery;

  /// When true, show the edited label (subject to [editedOpacity]).
  final bool edited;

  /// Opacity of the “edited” prefix (0→1 during edited-enter).
  final double editedOpacity;

  /// `HH:mm` of [dt] in local time.
  static String formatTime(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static const double _editedGap = 4;

  /// The labels' font size before the text scale.
  static const double fontSize = 11;

  // The middle of a digit's height above the baseline, in ems: digits
  // stand on the baseline and rise a cap height, about 0.71 em in a sans.
  static const double _digitMiddle = 0.355;

  /// How far above the time's baseline the middle of its digits is under
  /// [scaler]: the line a mark beside the time is centred on.
  ///
  /// Centring the mark on the label's box instead puts it wherever the
  /// font splits its ascent and descent: the box is one em tall at a line
  /// height of 1, and a font whose ascent takes more of it sets its digits
  /// lower, so a box-centred mark rode above them. The baseline is the
  /// font's own, so only the cap height is assumed.
  static double lineMiddleAboveBaseline(TextScaler scaler) =>
      scaler.scale(fontSize) * _digitMiddle;

  /// The gap between the time and the status glyph after it.
  static const double statusGap = 3;

  /// The side of the status glyph's square box.
  static const double statusSize = 14;

  /// The width the status glyph adds after the time: its gap and its box.
  static const double statusWidth = statusGap + statusSize;

  /// The size a meta of these values lays out at under [context], measured
  /// with the labels it paints: a host sizes the chrome around it (a time
  /// pill) to what it shows rather than to a guess.
  static Size sizeOf(
    BuildContext context, {
    required DateTime createdAt,
    required DeliveryGlyph? delivery,
    required bool edited,
  }) => DemoMessageMeta(
    createdAt: createdAt,
    // The colour picks no metric; the pill's makes the labels the ones the
    // pill's meta caches.
    color: MessageTokensScope.of(context).media.foreground,
    delivery: delivery,
    edited: edited,
  )._labels(context).size;

  /// Whether a meta of [delivery] shows a status glyph after its time: the
  /// user's own message on its way, sent or read. A failed one's badge is
  /// beside the meta, not in it.
  static bool showsStatus(DeliveryGlyph? delivery) => switch (delivery) {
    DeliveryGlyph.sending || DeliveryGlyph.sent || DeliveryGlyph.read => true,
    DeliveryGlyph.notSent || null => false,
  };

  _MetaLabels _labels(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final style = DefaultTextStyle.of(
      context,
    ).style.merge(TextStyle(color: color, fontSize: fontSize, height: 1));
    TextPainter label(String text) => CachedLabel.painterFor(
      text,
      style,
      scaler: scaler,
      direction: direction,
    );
    TextPainter glyph(IconData icon) => CachedLabel.painterFor(
      String.fromCharCode(icon.codePoint),
      TextStyle(
        inherit: false,
        color: color,
        // The clock's face fills its box; the checks' strokes do not.
        fontSize: icon == Icons.schedule ? statusSize - 2 : statusSize,
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        height: 1,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      scaler: scaler,
      direction: direction,
    );
    // Every glyph a status shows, so a motion can paint the one it leaves.
    final glyphs = delivery == null
        ? const <DeliveryGlyph, TextPainter>{}
        : {
            DeliveryGlyph.sending: glyph(Icons.schedule),
            DeliveryGlyph.sent: glyph(Icons.done),
            DeliveryGlyph.read: glyph(Icons.done_all),
          };
    return _MetaLabels(
      direction: direction,
      time: label(formatTime(createdAt)),
      edited: edited ? label(context.l10n.messageEdited) : null,
      status: delivery?.label(context.l10n),
      delivery: delivery,
      glyphs: glyphs,
      color: color,
    );
  }

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderDemoMessageMeta(
    labels: _labels(context),
    editedOpacity: editedOpacity,
    motion: motion,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    // The render object is this widget's own: private with its labels.
    // ignore: library_private_types_in_public_api
    covariant _RenderDemoMessageMeta renderObject,
  ) {
    renderObject
      ..labels = _labels(context)
      ..editedOpacity = editedOpacity
      ..motion = motion;
  }
}

/// A bubble's meta set on the body's last line as the platform sets it:
/// the time's baseline [timeBelowBodyBaseline] below that line's baseline,
/// whatever the meta's own height.
///
/// The bubble lays its meta out with the meta's bottom on the body's
/// bottom. That puts the time wherever the meta's box and the body's line
/// height leave it: above the body's baseline with a tall line, and higher
/// still when the meta grew (a failed message's badge once did). This
/// keeps the meta's layout box where the bubble puts it, so the bubble's
/// size does not change, and draws (and hits) the meta moved by the
/// difference, measured from the meta's own baseline.
class DemoMetaOnBodyLine extends SingleChildRenderObjectWidget {
  /// [child], a meta, set on the last line of a body laid out in
  /// [bodyStyle] under [bodyScaler].
  const DemoMetaOnBodyLine({
    required this.bodyStyle,
    required this.bodyScaler,
    required Widget super.child,
    super.key,
  });

  /// The body's text style, whole, as its text lays out in it.
  final TextStyle bodyStyle;

  /// The text scale the body lays out under: its own, which need not be
  /// the ambient one the time follows.
  final TextScaler bodyScaler;

  /// The gap between the bottom of the body's last line and the bottom of
  /// the time's line, not scaled with the text: the time's line ends this
  /// much lower.
  static const double lineBottomDrop = 3;

  // The measures of each body style, scale and time font met, so a row's
  // build reads them without laying text out.
  static final Map<Object, _OnBodyLineMeasures> _measures = {};

  /// How far below the body's last baseline the time's baseline sits under
  /// [context]: the time's line ends [lineBottomDrop] below the body's
  /// line, both lines as tall as their font (no extra line height), so the
  /// difference of the two fonts' descents adds to it.
  static double timeBelowBodyBaseline(
    BuildContext context, {
    required TextStyle bodyStyle,
    required TextScaler bodyScaler,
  }) => _measuresOf(context, bodyStyle, bodyScaler).timeBelowBodyBaseline;

  /// How far below its last baseline a body line in [bodyStyle] ends under
  /// [bodyScaler], with the style's line height.
  static double bodyLineBelowBaseline(
    BuildContext context, {
    required TextStyle bodyStyle,
    required TextScaler bodyScaler,
  }) => _measuresOf(context, bodyStyle, bodyScaler).bodyLineBelowBaseline;

  static _OnBodyLineMeasures _measuresOf(
    BuildContext context,
    TextStyle bodyStyle,
    TextScaler bodyScaler,
  ) {
    final time = DefaultTextStyle.of(context).style;
    final timeScaler = MediaQuery.textScalerOf(context);
    return _measures[(
      bodyStyle,
      bodyScaler,
      time.fontFamily,
      time.fontWeight,
      timeScaler,
    )] ??= (
      bodyLineBelowBaseline: _belowBaseline(bodyStyle, bodyScaler),
      timeBelowBodyBaseline:
          lineBottomDrop +
          _descent(bodyStyle, bodyStyle.fontSize ?? 14, bodyScaler) -
          _descent(time, DemoMessageMeta.fontSize, timeScaler),
    );
  }

  // The font's own descent at [size], without the style's line height.
  static double _descent(TextStyle style, double size, TextScaler scaler) =>
      _belowBaseline(
        TextStyle(
          inherit: false,
          fontFamily: style.fontFamily,
          fontFamilyFallback: style.fontFamilyFallback,
          fontSize: size,
          fontWeight: style.fontWeight,
        ),
        scaler,
      );

  static double _belowBaseline(TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: 'H', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final below =
        painter.height -
        painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.dispose();
    return below;
  }

  @override
  RenderObject createRenderObject(BuildContext context) {
    final measures = _measuresOf(context, bodyStyle, bodyScaler);
    return _RenderMetaOnBodyLine(
      bodyLineBelowBaseline: measures.bodyLineBelowBaseline,
      timeBelowBodyBaseline: measures.timeBelowBodyBaseline,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    // The render object is this widget's own.
    // ignore: library_private_types_in_public_api
    covariant _RenderMetaOnBodyLine renderObject,
  ) {
    final measures = _measuresOf(context, bodyStyle, bodyScaler);
    renderObject
      ..bodyLineBelowBaseline = measures.bodyLineBelowBaseline
      ..timeBelowBodyBaseline = measures.timeBelowBodyBaseline;
  }
}

typedef _OnBodyLineMeasures = ({
  double bodyLineBelowBaseline,
  double timeBelowBodyBaseline,
});

/// Render object of [DemoMetaOnBodyLine]: lays out as its child, draws it
/// [_drop] lower.
class _RenderMetaOnBodyLine extends RenderProxyBox {
  _RenderMetaOnBodyLine({
    required double bodyLineBelowBaseline,
    required double timeBelowBodyBaseline,
  }) : _bodyLineBelowBaseline = bodyLineBelowBaseline,
       _timeBelowBodyBaseline = timeBelowBodyBaseline;

  double _bodyLineBelowBaseline;
  set bodyLineBelowBaseline(double value) {
    if (value == _bodyLineBelowBaseline) return;
    _bodyLineBelowBaseline = value;
    markNeedsLayout();
  }

  double _timeBelowBodyBaseline;
  set timeBelowBodyBaseline(double value) {
    if (value == _timeBelowBodyBaseline) return;
    _timeBelowBodyBaseline = value;
    markNeedsLayout();
  }

  double _drop = 0;

  @override
  void performLayout() {
    super.performLayout();
    // The meta's bottom is the body's bottom: the body's baseline is
    // [_bodyLineBelowBaseline] above it, the time's is the meta's height
    // less its baseline above it.
    final baseline = switch (child?.getDistanceToBaseline(
      TextBaseline.alphabetic,
      onlyReal: true,
    )) {
      final baseline? => baseline,
      null => size.height,
    };
    _drop =
        _timeBelowBodyBaseline -
        _bodyLineBelowBaseline +
        (size.height - baseline);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      switch (super.computeDistanceToActualBaseline(baseline)) {
        final distance? => distance + _drop,
        null => null,
      };

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset.translate(0, _drop));

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(0, _drop),
        position: position,
        hitTest: (result, transformed) =>
            super.hitTest(result, position: transformed),
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(0, _drop, 0, 1);
}

/// The laid-out painters one meta shows.
@immutable
class _MetaLabels {
  const _MetaLabels({
    required this.direction,
    required this.time,
    required this.color,
    this.edited,
    this.status,
    this.delivery,
    this.glyphs = const {},
  });

  final TextDirection direction;
  final TextPainter time;
  final TextPainter? edited;
  final Color color;

  /// The spoken status after the time, or null.
  final String? status;

  /// The status shown; null for another's message.
  final DeliveryGlyph? delivery;

  /// The glyph of each status, for the user's own message.
  final Map<DeliveryGlyph, TextPainter> glyphs;

  /// The glyph at rest: none for a failed message (its badge is beside).
  TextPainter? get ticks => glyphs[delivery];

  /// The row's size: the labels side by side, as tall as the tallest of
  /// them and, for the user's own message, the status glyph's square box.
  ///
  /// The box counts whatever the status, a failed message's (no glyph, a
  /// badge after the meta) among them: a bubble sets the meta on the last
  /// line's bottom with the time centred in it, so a meta that lost the
  /// box when the send failed moved its time down from a sent message's.
  Size get size {
    var width = time.width;
    if (edited case final edited?) {
      width += edited.width + DemoMessageMeta._editedGap;
    }
    if (ticks != null) width += DemoMessageMeta.statusWidth;
    final height = math.max(
      math.max(time.height, edited?.height ?? 0),
      delivery == null ? 0.0 : DemoMessageMeta.statusSize,
    );
    return Size(width, height);
  }

  bool sameAs(_MetaLabels other) =>
      direction == other.direction &&
      identical(time, other.time) &&
      identical(edited, other.edited) &&
      status == other.status &&
      delivery == other.delivery &&
      color == other.color &&
      DeliveryGlyph.values.every(
        (status) => identical(glyphs[status], other.glyphs[status]),
      );
}

/// Render object of [DemoMessageMeta]: the labels in a row, each centred on
/// its height, ticks in a square box.
class _RenderDemoMessageMeta extends RenderBox {
  _RenderDemoMessageMeta({
    required _MetaLabels labels,
    required double editedOpacity,
    DeliveryMarkMotion? motion,
  }) : _labels = labels,
       _editedOpacity = editedOpacity.clamp(0.0, 1.0),
       _motion = motion;

  DeliveryMarkMotion? _motion;
  set motion(DeliveryMarkMotion? value) {
    if (identical(value, _motion)) return;
    if (attached) _motion?.removeListener(markNeedsPaint);
    _motion = value;
    if (attached) _motion?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _motion?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _motion?.removeListener(markNeedsPaint);
    super.detach();
  }

  _MetaLabels _labels;
  set labels(_MetaLabels value) {
    if (value.sameAs(_labels)) return;
    if ((value.edited == null) != (_labels.edited == null)) {
      markNeedsCompositingBitsUpdate();
    }
    _labels = value;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  double _editedOpacity;
  set editedOpacity(double value) {
    final clamped = value.clamp(0.0, 1.0);
    if (clamped == _editedOpacity) return;
    final shownChanged = (clamped > 0) != (_editedOpacity > 0);
    final fadingChanged = _fading(clamped) != _fading(_editedOpacity);
    _editedOpacity = clamped;
    if (fadingChanged) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    if (shownChanged) markNeedsSemanticsUpdate();
  }

  /// A part-transparent “edited” paints through an opacity layer.
  static bool _fading(double opacity) => opacity > 0 && opacity < 1;

  @override
  bool get alwaysNeedsCompositing =>
      _labels.edited != null && _fading(_editedOpacity);

  // Left edges in the row's own left-to-right order, set by layout.
  double _editedX = 0;
  double _timeX = 0;
  double _ticksX = 0;

  double get _rowHeight => _labels.size.height;

  double get _rowWidth => _labels.size.width;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(Size(_rowWidth, _rowHeight));

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
    var x = 0.0;
    if (_labels.edited case final edited?) {
      _editedX = x;
      x += edited.width + DemoMessageMeta._editedGap;
    }
    _timeX = x;
    x += _labels.time.width + DemoMessageMeta.statusGap;
    _ticksX = x;
  }

  // The time's baseline, so a row can line a mark up on the time's digits
  // (`DemoMessageMeta.lineMiddleAboveBaseline`).
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final time = _labels.time;
    return (size.height - time.height) / 2 +
        time.computeDistanceToActualBaseline(baseline);
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final time = _labels.time;
    return (computeDryLayout(constraints).height - time.height) / 2 +
        time.computeDistanceToActualBaseline(baseline);
  }

  @override
  double computeMinIntrinsicWidth(double height) => _rowWidth;

  @override
  double computeMaxIntrinsicWidth(double height) => _rowWidth;

  @override
  double computeMinIntrinsicHeight(double width) => _rowHeight;

  @override
  double computeMaxIntrinsicHeight(double width) => _rowHeight;

  @override
  bool hitTestSelf(Offset position) => true;

  /// Where an item of [width] whose row-order left edge is [x] paints, with
  /// the row mirrored for right-to-left text.
  double _left(double x, double width) =>
      _labels.direction == TextDirection.ltr ? x : size.width - x - width;

  @override
  void paint(PaintingContext context, Offset offset) {
    final height = size.height;
    void label(Canvas canvas, Offset origin, TextPainter painter, double x) =>
        painter.paint(
          canvas,
          origin +
              Offset(_left(x, painter.width), (height - painter.height) / 2),
        );

    if (_labels.edited case final edited? when _editedOpacity > 0) {
      if (_editedOpacity == 1) {
        label(context.canvas, offset, edited, _editedX);
      } else {
        context.pushOpacity(
          offset,
          (_editedOpacity * 255).round(),
          (context, offset) => label(context.canvas, offset, edited, _editedX),
        );
      }
    }
    label(context.canvas, offset, _labels.time, _timeX);
    if (_labels.delivery != null) {
      const box = DemoMessageMeta.statusSize;
      _paintStatus(
        context.canvas,
        offset +
            Offset(_left(_ticksX, box) + box / 2, (height - box) / 2 + box / 2),
      );
    }
  }

  // --- Status glyph -----------------------------------------------------------

  // Where the two checks of the double-check glyph sit against the single
  // check's, as fractions of the glyph's size: its front check is the
  // single one moved right, its back check the single one moved left. The
  // slide moves the single check to its back place, so its last frame is
  // the glyph at rest; a fixed distance would end apart from it.
  static const double _frontCheckShift = 2.66 / 24;
  static const double _backCheckShift = 3 / 24;

  /// The status glyph centred on [center]: at rest, or in the motion's
  /// change.
  void _paintStatus(Canvas canvas, Offset center) {
    final glyphs = _labels.glyphs;
    final motion = _motion;
    switch (motion?.transition) {
      case DeliveryMarkTransition(
        kind: DeliveryMarkMotionKind.crossFade,
        :final from,
        :final to,
        :final progress,
      ):
        final t = Curves.ease.transform(progress);
        final scaleFrom = motion!.policy.crossFadeScaleFrom;
        _paintGlyph(
          canvas,
          glyphs[from],
          center,
          scale: scaleFrom + (1 - scaleFrom) * (1 - t),
          opacity: 1 - t,
        );
        _paintGlyph(
          canvas,
          glyphs[to],
          center,
          scale: scaleFrom + (1 - scaleFrom) * t,
          opacity: t,
        );
      case DeliveryMarkTransition(
        kind: DeliveryMarkMotionKind.checkSlide,
        :final progress,
      ):
        final t = Curves.ease.transform(progress);
        final check = glyphs[DeliveryGlyph.sent];
        final size = check?.height ?? 0;
        // The single check moves aside; the second is at its place at once.
        _paintGlyph(
          canvas,
          check,
          center.translate(-_backCheckShift * size * t, 0),
        );
        _paintGlyph(
          canvas,
          check,
          center.translate(_frontCheckShift * size, 0),
        );
      case DeliveryMarkTransition(
        kind: DeliveryMarkMotionKind.checkPop,
        :final to,
        :final progress,
      ):
        final popFrom = motion!.policy.checkPopFrom;
        _paintGlyph(
          canvas,
          glyphs[to],
          center,
          scale: popFrom + (1 - popFrom) * Curves.easeOut.transform(progress),
        );
      case null:
        if (motion != null &&
            motion.turning &&
            _labels.delivery == DeliveryGlyph.sending) {
          _paintTurningClock(canvas, center, motion);
        } else {
          _paintGlyph(canvas, _labels.ticks, center);
        }
    }
  }

  void _paintGlyph(
    Canvas canvas,
    TextPainter? glyph,
    Offset center, {
    double scale = 1,
    double opacity = 1,
  }) {
    if (glyph == null || opacity <= 0) return;
    final topLeft = center - Offset(glyph.width / 2, glyph.height / 2);
    if (scale == 1 && opacity >= 1) {
      glyph.paint(canvas, topLeft);
      return;
    }
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(scale)
      ..translate(-center.dx, -center.dy);
    if (opacity < 1) {
      canvas.saveLayer(
        Rect.fromCenter(
          center: center,
          width: glyph.width,
          height: glyph.height,
        ).inflate(1),
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
      );
      glyph.paint(canvas, topLeft);
      canvas.restore();
    } else {
      glyph.paint(canvas, topLeft);
    }
    canvas.restore();
  }

  // The sending clock drawn in parts, so its frame (with the short hand)
  // and its long hand turn on their own periods.
  void _paintTurningClock(
    Canvas canvas,
    Offset center,
    DeliveryMarkMotion motion,
  ) {
    const radius = (DemoMessageMeta.statusSize - 2) * 0.4;
    final stroke = Paint()
      ..color = _labels.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, stroke);
    Offset hand(double turns, double length) {
      final angle = turns * 2 * math.pi - math.pi / 2;
      return center + Offset(math.cos(angle), math.sin(angle)) * length;
    }

    // The hands are one stroke through the centre, so they meet in a join.
    canvas.drawPath(
      ChromeStrokeGlyph.polylines([
        [
          hand(motion.clockTurns, radius * 0.5),
          center,
          hand(motion.handTurns, radius * 0.75),
        ],
      ]).path,
      ChromeStrokeGlyph.strokePaint(_labels.color, weight: 1.2),
    );
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final time = _labels.time.plainText;
    final shown = switch (_labels.edited) {
      final edited? when _editedOpacity > 0 => '${edited.plainText} $time',
      _ => time,
    };
    config
      ..label = switch (_labels.status) {
        final status? => '$shown, $status',
        null => shown,
      }
      ..textDirection = _labels.direction;
  }
}
