import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:chat_ui/src/record/skin/chat_record_round_skin.dart';
import 'package:chat_ui/src/record/skin/record_light.dart';
import 'package:chat_ui/src/record/skin/record_pinch.dart';
import 'package:chat_ui/src/record/skin/record_round_frames.dart';
import 'package:chat_ui/src/record/skin/record_round_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/rendering.dart' show BoxHitTestResult;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show RecordPicture;

/// Builds one part of a round video's picture from its [skin].
///
/// The part is built again whenever the skin moves.
typedef ChatRecordRoundPartBuilder =
    Widget Function(BuildContext context, ChatRecordRoundSkin skin);

/// The picture a round video is recorded in, over the chat: the circle with
/// the camera, the ring that fills with the time, the buttons of the camera,
/// and the chat gone dark behind it.
///
/// The host lays it over the whole screen, the header too, and under the
/// composer, which has the lowest [covered] of it:
///
/// ```dart
/// Stack(children: [
///   chat,
///   Positioned.fill(
///     child: ChatRecordRound(skin: round, covered: composerHeight),
///   ),
///   composer,
/// ])
/// ```
///
/// It is nothing while no round video is recorded. Every part is a slot: a
/// part from a builder is placed, faded and moved as the stock one is.
class ChatRecordRound extends StatefulWidget {
  /// The picture of [skin].
  const ChatRecordRound({
    required this.skin,
    this.covered = 0,
    this.pictureBuilder,
    this.placeholderBuilder,
    this.coverBuilder,
    this.ringBuilder,
    this.veilBuilder,
    this.cameraBuilder,
    this.arrivalBuilder,
    super.key,
  });

  /// What is drawn.
  final ChatRecordRoundSkin skin;

  /// How much of the height at the bottom is under the top of the composer's
  /// row, the keyboard under it included. Nothing of the picture is there but
  /// the dark, which goes on to the bottom.
  final double covered;

  /// The moving picture, in a square the circle is cut from; null for the
  /// texture of `skin.picture`.
  final ChatRecordRoundPartBuilder? pictureBuilder;

  /// What the circle shows before there is any picture, such as the last one
  /// of the time before, blurred; null for a plain colour.
  final ChatRecordRoundPartBuilder? placeholderBuilder;

  /// What lies over the placeholder or the blurred picture until the camera
  /// is there; null for a shade with a light that runs over it.
  final ChatRecordRoundPartBuilder? coverBuilder;

  /// The ring, in the square of the circle, past which it may draw; null for
  /// the stock one.
  final ChatRecordRoundPartBuilder? ringBuilder;

  /// What lies over the chat; null for one colour.
  final ChatRecordRoundPartBuilder? veilBuilder;

  /// The buttons of the camera, which call `skin.switchCamera` and
  /// `skin.toggleFlash`, over all of the stage; null for the stock ones.
  final ChatRecordRoundPartBuilder? cameraBuilder;

  /// The picture of the row a sent round video flies into: it comes over the
  /// flying one. Null for none.
  final ChatRecordRoundPartBuilder? arrivalBuilder;

  /// The circle.
  static const Key pictureKey = ValueKey('ChatRecordRound.picture');

  /// The button that changes the camera.
  static const Key switchKey = ValueKey('ChatRecordRound.switch');

  /// The button of the light.
  static const Key flashKey = ValueKey('ChatRecordRound.flash');

  @override
  State<ChatRecordRound> createState() => _ChatRecordRoundState();
}

class _ChatRecordRoundState extends State<ChatRecordRound> {
  final GlobalKey _camera = GlobalKey();
  late final RecordPinch _pinch = RecordPinch(
    onScale: (scale) => _skin.zoom(scale),
    onEnd: () => _skin.endZoom(),
  );

  ChatRecordRoundSkin get _skin => widget.skin;

  @override
  void initState() {
    super.initState();
    _attach(_skin);
  }

  @override
  void didUpdateWidget(ChatRecordRound oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.skin, widget.skin)) return;
    _pinch.clear();
    _detach(oldWidget.skin);
    _attach(_skin);
  }

  @override
  void dispose() {
    _pinch.clear();
    _detach(_skin);
    super.dispose();
  }

  void _attach(ChatRecordRoundSkin skin) => skin
    ..placeStage(_origin)
    ..skin.record.addInside(_isOnPart);

  void _detach(ChatRecordRoundSkin skin) => skin
    ..placeStage(null)
    ..skin.record.removeInside(_isOnPart);

  /// Whether [position] is over the picture or a button of the camera. The
  /// rest of the stage is the chat.
  bool _isOnPart(Offset position) {
    final origin = _origin();
    if (origin == null || !_skin.moment.isShown) return false;
    final circle = _skin.frame.picture;
    if ((position - origin - circle.center).distance <= circle.width / 2) {
      return true;
    }
    return switch (_camera.currentContext?.findRenderObject()) {
      final RenderBox box when box.hasSize => box.hitTest(
        BoxHitTestResult(),
        position: box.globalToLocal(position),
      ),
      _ => false,
    };
  }

  void _onFinger(PointerDownEvent event) {
    final circle = _skin.frame.picture;
    final isInside = switch (_skin.spec.zoomArea) {
      RecordZoomArea.circle =>
        (event.localPosition - circle.center).distance <= circle.width / 2,
      RecordZoomArea.stage => true,
      null => false,
    };
    // Fingers that were there before it could come nearer do not count.
    if (isInside && _skin.canZoom) {
      _pinch.down(event.pointer, event.localPosition);
    }
  }

  Offset? _origin() => switch (context.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize => box.localToGlobal(
      Offset.zero,
    ),
    _ => null,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _skin.layOut(constraints.biggest, covered: widget.covered);
      return RepaintBoundary(
        child: ChromeTextRoot(
          child: ListenableBuilder(
            listenable: _skin,
            builder: (context, _) => _skin.moment.isShown
                ? _stage(context, _skin.frame)
                : const SizedBox.expand(),
          ),
        ),
      );
    },
  );

  Widget _stage(BuildContext context, RecordRoundFrame frame) {
    final spec = _skin.spec;
    final tokens = ChromeThemeScope.recordOf(context).round;
    final rest = _skin.place.picture;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        if (spec.isModal && _skin.moment.leaving == null)
          const Listener(
            behavior: HitTestBehavior.opaque,
            child: SizedBox.expand(),
          ),
        if (frame.veil > 0)
          IgnorePointer(
            child: switch (widget.veilBuilder) {
              final builder? => Opacity(
                opacity: frame.veil.clamp(0, 1),
                child: builder(context, _skin),
              ),
              null => ColoredBox(
                color: tokens.veil.withValues(
                  alpha: tokens.veil.a * frame.veil.clamp(0, 1),
                ),
              ),
            },
          ),
        if (spec.light.isUnder && frame.light > 0) _light(frame, tokens),
        if (!rest.isEmpty && frame.alpha > 0 && frame.scale > 0)
          Positioned.fromRect(
            rect: rest,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Transform(
                  transform: Matrix4.identity()
                    ..translateByDouble(
                      frame.picture.left - rest.left,
                      frame.picture.top - rest.top,
                      0,
                      1,
                    )
                    ..scaleByDouble(frame.scale, frame.scale, 1, 1),
                  child: Opacity(
                    opacity: frame.alpha.clamp(0, 1),
                    child: _circle(context, frame, tokens, rest.width),
                  ),
                ),
              ),
            ),
          ),
        if (spec.light.isOver && frame.light > 0) _light(frame, tokens),
        if (spec.zoomArea != null && _skin.moment.leaving == null)
          Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _onFinger,
            onPointerMove: (event) =>
                _pinch.move(event.pointer, event.localPosition),
            onPointerUp: (event) => _pinch.up(event.pointer),
            onPointerCancel: (event) => _pinch.up(event.pointer),
          ),
        if (_skin.hasCamera && frame.buttons > 0)
          Opacity(
            key: _camera,
            opacity: frame.buttons.clamp(0, 1),
            child:
                widget.cameraBuilder?.call(context, _skin) ??
                _CameraButtons(skin: _skin),
          ),
      ],
    );
  }

  Widget _light(RecordRoundFrame frame, RecordRoundTokens tokens) =>
      IgnorePointer(
        child: CustomPaint(
          painter: RecordLightPainter(
            light: frame.light,
            color: tokens.light,
            circle: _skin.place.picture,
            spec: _skin.spec.light,
          ),
        ),
      );

  Widget _circle(
    BuildContext context,
    RecordRoundFrame frame,
    RecordRoundTokens tokens,
    double side,
  ) {
    final spec = _skin.spec;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        if (spec.shadow > 0)
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: tokens.shadow, blurRadius: spec.shadow),
              ],
            ),
          ),
        Transform(
          key: ChatRecordRound.pictureKey,
          alignment: Alignment.center,
          transform: frame.turn == 0
              ? Matrix4.identity()
              : (Matrix4.identity()
                  // Seen from eight times its height.
                  ..setEntry(3, 2, 1 / (8 * math.max(side, 1)))
                  ..rotateY(frame.turn * math.pi / 180)),
          child: ClipOval(
            child: ColoredBox(
              color: tokens.stand,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (frame.cover < 1) _picture(context),
                  if (frame.cover > 0)
                    Opacity(
                      opacity: frame.cover.clamp(0, 1),
                      child: _cover(context, frame, tokens),
                    ),
                  if (widget.arrivalBuilder case final builder?
                      when frame.arrival > 0)
                    Opacity(
                      opacity: frame.arrival.clamp(0, 1),
                      child: builder(context, _skin),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (frame.ring > 0)
          Opacity(
            opacity: frame.ring.clamp(0, 1),
            child:
                widget.ringBuilder?.call(context, _skin) ??
                CustomPaint(
                  painter: RecordRingPainter(
                    sweep: frame.sweep,
                    color: tokens.ring,
                    spec: spec,
                  ),
                ),
          ),
      ],
    );
  }

  Widget _picture(BuildContext context) =>
      widget.pictureBuilder?.call(context, _skin) ??
      Stack(
        fit: StackFit.expand,
        children: [
          if (_skin.cover case final cover?)
            Image.memory(cover, fit: BoxFit.cover, gaplessPlayback: true),
          if (_skin.picture case final picture?) RecordPictureView(picture),
        ],
      );

  Widget _cover(
    BuildContext context,
    RecordRoundFrame frame,
    RecordRoundTokens tokens,
  ) {
    final spec = _skin.spec;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_skin.coversPicture)
          _Blurred(blur: spec.coverBlur, child: _picture(context))
        else
          widget.placeholderBuilder?.call(context, _skin) ??
              ColoredBox(color: tokens.stand),
        widget.coverBuilder?.call(context, _skin) ??
            CustomPaint(
              painter: _CoverPainter(
                sheen: frame.sheen,
                spec: spec,
                tokens: tokens,
              ),
            ),
      ],
    );
  }
}

/// A [picture] in the square it is given: turned upright, mirrored where it is
/// shown so, and as large as fills the square.
class RecordPictureView extends StatelessWidget {
  /// Shows [picture].
  const RecordPictureView(this.picture, {super.key});

  /// The moving picture.
  final RecordPicture picture;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.cover,
    clipBehavior: Clip.hardEdge,
    child: Transform.flip(
      flipX: picture.isMirrored,
      child: RotatedBox(
        quarterTurns: picture.quarterTurns,
        child: SizedBox(
          width: picture.size.width.toDouble(),
          height: picture.size.height.toDouble(),
          child: Texture(textureId: picture.textureId),
        ),
      ),
    ),
  );
}

class _Blurred extends StatelessWidget {
  const _Blurred({required this.blur, required this.child});

  final double blur;
  final Widget child;

  @override
  Widget build(BuildContext context) => blur <= 0
      ? child
      : ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: blur,
            sigmaY: blur,
            tileMode: TileMode.clamp,
          ),
          child: child,
        );
}

/// Draws the ring around a circle that fills its box: the part to come and
/// the part that is over, from the top on.
final class RecordRingPainter extends CustomPainter {
  /// A ring filled to [sweep].
  const RecordRingPainter({
    required this.sweep,
    required this.color,
    required this.spec,
  });

  /// How far it is filled, 0 to 1.
  final double sweep;

  /// Its colour.
  final Color color;

  /// Its place and width.
  final RecordRoundSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    if (spec.ringWidth <= 0) return;
    final line = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 + spec.ringOffset,
    );
    Paint paint(double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = spec.ringWidth
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: color.a * alpha);
    if (spec.trackAlpha > 0) canvas.drawOval(line, paint(spec.trackAlpha));
    if (sweep > 0) {
      canvas.drawArc(
        line,
        -math.pi / 2,
        2 * math.pi * sweep,
        false,
        paint(spec.ringAlpha),
      );
    }
  }

  @override
  bool shouldRepaint(RecordRingPainter oldDelegate) =>
      oldDelegate.sweep != sweep ||
      oldDelegate.color != color ||
      oldDelegate.spec != spec;
}

final class _CoverPainter extends CustomPainter {
  const _CoverPainter({
    required this.sheen,
    required this.spec,
    required this.tokens,
  });

  final double? sheen;
  final RecordRoundSpec spec;
  final RecordRoundTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Offset.zero & size;
    canvas.drawOval(circle, Paint()..color = tokens.cover);
    final sheen = this.sheen;
    if (sheen == null) return;
    final band = Rect.fromLTWH(sheen, 0, spec.sheenWidth, size.height);
    Shader light(Color color) => LinearGradient(
      colors: [color.withValues(alpha: 0), color, color.withValues(alpha: 0)],
    ).createShader(band);
    canvas.drawOval(circle, Paint()..shader = light(tokens.sheen));
    if (spec.sheenEdge > 0) {
      canvas.drawOval(
        circle.deflate(spec.sheenEdge / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = spec.sheenEdge
          ..shader = light(tokens.sheenEdge),
      );
    }
  }

  @override
  bool shouldRepaint(_CoverPainter oldDelegate) =>
      oldDelegate.sheen != sheen ||
      oldDelegate.spec != spec ||
      oldDelegate.tokens != tokens;
}

class _CameraButtons extends StatelessWidget {
  const _CameraButtons({required this.skin});

  final ChatRecordRoundSkin skin;

  @override
  Widget build(BuildContext context) {
    final spec = skin.spec.camera;
    if (spec == null) return const SizedBox.shrink();
    final tokens = ChromeThemeScope.recordOf(context).round;
    final strings = ChromeStringsScope.recordOf(context);
    final camera = skin.camera;
    final (:first, :last) = skin.place.cameraButtons(
      spec,
      Directionality.of(context),
    );
    // A light alone has the first place.
    final flashPlace = camera.canSwitch ? last : first;
    final places = [
      if (camera.canSwitch) first,
      if (camera.hasFlash) flashPlace,
    ];
    final backs = spec.isJoined && places.length > 1
        ? [first.expandToInclude(last)]
        : places;
    return Stack(
      children: [
        for (final back in backs)
          Positioned.fromRect(
            rect: back.deflate(spec.inset),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.cameraFill,
                borderRadius: BorderRadius.circular(spec.size / 2),
                border: spec.rim > 0
                    ? Border.all(color: tokens.cameraRim, width: spec.rim)
                    : null,
              ),
            ),
          ),
        if (camera.canSwitch)
          _button(
            key: ChatRecordRound.switchKey,
            place: first,
            spec: spec,
            color: tokens.cameraIcon,
            icon: spec.switchIcon,
            label: strings.switchCamera,
            onTap: skin.switchCamera,
          ),
        if (camera.hasFlash)
          _button(
            key: ChatRecordRound.flashKey,
            place: flashPlace,
            spec: spec,
            color: tokens.cameraIcon,
            icon: camera.isFlashOn ? spec.flashOnIcon : spec.flashOffIcon,
            label: camera.isFlashOn ? strings.flashOff : strings.flashOn,
            onTap: skin.toggleFlash,
          ),
      ],
    );
  }

  Widget _button({
    required Key key,
    required Rect place,
    required RecordCameraSpec spec,
    required Color color,
    required ChromeIconId icon,
    required String label,
    required VoidCallback onTap,
  }) => Positioned.fromRect(
    rect: place,
    child: Semantics(
      container: true,
      button: true,
      label: label,
      child: ChromeInk(
        key: key,
        color: color.withValues(alpha: 0.12),
        circleRadius: spec.size / 2 - spec.inset,
        onTap: onTap,
        child: Center(
          child: AnimatedChromeIcon(icon, size: spec.iconSize, color: color),
        ),
      ),
    ),
  );
}
