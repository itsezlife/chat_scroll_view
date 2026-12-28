import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/widgets.dart';

/// The line that sets how loud a sound picker's choice is, with the number
/// after it.
class SoundPickerVolume extends StatelessWidget {
  /// The line of [view].
  const SoundPickerVolume({required this.view, super.key});

  /// Key of the line itself.
  static const ValueKey<String> lineKey = ValueKey('sound-picker-volume');

  /// What it is of.
  final SoundPickerView view;

  @override
  Widget build(BuildContext context) {
    final SoundPickerView(:style, :colors, :state, :picker) = view;
    final spec = style.volume;
    final least = picker.policy.leastVolume;
    final share = ((state.volume - least) / (1 - least)).clamp(0.0, 1.0);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    double stepped(int by) =>
        _whole(state.volume + by * spec.step).clamp(least, 1);
    return Padding(
      padding: spec.padding,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              key: lineKey,
              container: true,
              slider: true,
              label: ChromeStringsScope.soundPickerOf(context).volume,
              value: _percentOf(state.volume),
              increasedValue: _percentOf(stepped(1)),
              decreasedValue: _percentOf(stepped(-1)),
              onIncrease: () => picker.setVolume(stepped(1)),
              onDecrease: () => picker.setVolume(stepped(-1)),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  double at(Offset point) {
                    final along =
                        (point.dx - spec.knob / 2) /
                        (constraints.maxWidth - spec.knob);
                    final share = (isRtl ? 1 - along : along).clamp(0.0, 1.0);
                    return _whole(least + (1 - least) * share);
                  }

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    dragStartBehavior: DragStartBehavior.down,
                    onTapUp: (details) =>
                        picker.setVolume(at(details.localPosition)),
                    onHorizontalDragStart: (details) =>
                        picker.moveVolume(at(details.localPosition)),
                    onHorizontalDragUpdate: (details) =>
                        picker.moveVolume(at(details.localPosition)),
                    onHorizontalDragEnd: (_) =>
                        picker.setVolume(picker.value.volume),
                    child: CustomPaint(
                      size: Size(constraints.maxWidth, spec.height),
                      painter: _LinePainter(
                        share: share,
                        line: spec.line,
                        knob: spec.knob,
                        active: colors.accent,
                        track: colors.track,
                        isMirrored: isRtl,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SizedBox(
            width: spec.labelWidth,
            child: Text(
              _percentOf(state.volume),
              textAlign: TextAlign.end,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: ChromeTypography.of(
                context,
              ).copyWith(fontSize: spec.labelSize, color: colors.accent),
            ),
          ),
        ],
      ),
    );
  }

  // A volume is set in whole percents.
  static double _whole(double volume) => (volume * 100).round() / 100;

  static String _percentOf(double volume) => '${(volume * 100).round()}%';
}

final class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.share,
    required this.line,
    required this.knob,
    required this.active,
    required this.track,
    required this.isMirrored,
  });

  final double share;
  final double line;
  final double knob;
  final Color active;
  final Color track;
  final bool isMirrored;

  @override
  void paint(Canvas canvas, Size size) {
    if (isMirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final middle = size.height / 2;
    final at = knob / 2 + (size.width - knob) * share;
    RRect part(double from, double to) => RRect.fromLTRBR(
      from,
      middle - line / 2,
      to,
      middle + line / 2,
      Radius.circular(line / 2),
    );
    canvas
      ..drawRRect(part(at, size.width), Paint()..color = track)
      ..drawRRect(part(0, at), Paint()..color = active)
      ..drawCircle(Offset(at, middle), knob / 2, Paint()..color = active);
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.share != share ||
      old.line != line ||
      old.knob != knob ||
      old.active != active ||
      old.track != track ||
      old.isMirrored != isMirrored;
}
