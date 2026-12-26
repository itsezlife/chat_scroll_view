import 'package:chat_ui/src/sound_picker/skin/sound_picker_colors.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_frames.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// Tells whether a row is the chosen one: a radio or a check, by its spec.
class SoundPickerMark extends StatelessWidget {
  /// The mark of [spec].
  const SoundPickerMark({
    required this.spec,
    required this.colors,
    required this.isChosen,
    super.key,
  });

  /// Its look.
  final SoundPickerMarkSpec spec;

  /// Its colours.
  final SoundPickerColors colors;

  /// Whether the row is chosen.
  final bool isChosen;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: spec.size,
    child: switch (spec) {
      final SoundPickerMarkSpec$Radio radio => TweenAnimationBuilder<double>(
        tween: Tween(end: isChosen ? 1 : 0),
        duration: ChromeMotionScope.of(context).speed.scale(radio.duration),
        curve: radio.curve,
        builder: (context, progress, _) => CustomPaint(
          painter: _RadioPainter(
            SoundRadioFrame.at(
              progress,
              fill: radio.fill,
              size: radio.size,
              inset: radio.inset,
              dot: radio.dot,
            ),
            stroke: radio.stroke,
            idle: colors.idle,
            chosen: colors.accent,
          ),
        ),
      ),
      SoundPickerMarkSpec$Check() =>
        isChosen
            ? ChromeIcon(
                ChromeIconId.confirm,
                size: spec.size,
                color: colors.accent,
              )
            : null,
    },
  );
}

final class _RadioPainter extends CustomPainter {
  const _RadioPainter(
    this.frame, {
    required this.stroke,
    required this.idle,
    required this.chosen,
  });

  final SoundRadioFrame frame;
  final double stroke;
  final Color idle;
  final Color chosen;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()..color = Color.lerp(idle, chosen, frame.tint)!;
    if (frame.disc > frame.hole) {
      canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: center, radius: frame.disc))
          ..addOval(Rect.fromCircle(center: center, radius: frame.hole)),
        paint,
      );
    }
    canvas.drawCircle(
      center,
      frame.ring,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RadioPainter old) =>
      old.frame != frame ||
      old.stroke != stroke ||
      old.idle != idle ||
      old.chosen != chosen;
}

/// Tells whether a tone is selected, in the place of its [SoundPickerMark].
class SoundPickerSelectionMark extends StatelessWidget {
  /// The mark, [size] across.
  const SoundPickerSelectionMark({
    required this.size,
    required this.colors,
    required this.isSelected,
    super.key,
  });

  /// Across.
  final double size;

  /// Its colours.
  final SoundPickerColors colors;

  /// Whether the tone is selected.
  final bool isSelected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: isSelected ? colors.accent : null,
      border: isSelected ? null : Border.all(color: colors.idle, width: 2),
    ),
    child: SizedBox.square(
      dimension: size,
      child: isSelected
          ? ChromeIcon(
              ChromeIconId.confirm,
              size: size * 0.7,
              color: colors.onAccent,
            )
          : null,
    ),
  );
}
