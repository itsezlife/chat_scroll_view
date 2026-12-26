import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The line that sets how loud a sound picker's choice is, with the number
/// after it.
class SoundPickerVolume extends StatelessWidget {
  /// The line of [view].
  const SoundPickerVolume({required this.view, super.key});

  /// What it is of.
  final SoundPickerView view;

  @override
  Widget build(BuildContext context) {
    final SoundPickerView(:style, :colors, :state, :picker) = view;
    final spec = style.volume;
    final least = picker.policy.leastVolume;
    final share = ((state.volume - least) / (1 - least)).clamp(0.0, 1.0);
    return Padding(
      padding: spec.padding,
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: spec.height,
              child: CustomPaint(
                painter: _LinePainter(
                  share: share,
                  line: spec.line,
                  knob: spec.knob,
                  active: colors.accent,
                  track: colors.track,
                  direction: Directionality.of(context),
                ),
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

  static String _percentOf(double volume) => '${(volume * 100).round()}%';
}

final class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.share,
    required this.line,
    required this.knob,
    required this.active,
    required this.track,
    required this.direction,
  });

  final double share;
  final double line;
  final double knob;
  final Color active;
  final Color track;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == TextDirection.rtl) {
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
      old.direction != direction;
}
