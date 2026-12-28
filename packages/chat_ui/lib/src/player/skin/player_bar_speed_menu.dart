import 'dart:math' as math;

import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:chat_ui/src/player/player_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The rows of a player's speed menu: the slider where the policy has
/// one, then its steps.
abstract final class PlayerBarSpeedMenu {
  /// The rows of [player] as they are now, in the look of [menu]; none while
  /// it has nothing to show.
  static List<ChromeMenuEntry> entries(
    BuildContext context, {
    required PlayerControls player,
    required PlayerBarMenuSpec menu,
  }) {
    final (reading, rule) = (player.reading, player.speedRule);
    if (reading == null || rule == null) return const [];
    final strings = ChromeStringsScope.playerControlsOf(context);
    final slider = rule.slider;
    return [
      if (slider != null) ...[
        ChromeMenuEntry.custom(
          height: ChromeMenuSpeedSlider.height,
          builder: (context, _) => ListenableBuilder(
            listenable: player,
            builder: (context, _) => ChromeMenuSpeedSlider(
              speed: (player.reading ?? reading).menuSpeed,
              label: strings.speedSlider,
              writesLabel: menu.hasSliderLabel,
              range: ChromeMenuSpeedRange(
                min: slider.slowest,
                max: slider.fastest,
                stops: menu.stops,
              ),
              onChanged: (speed, {required isFinal}) {
                player.slideSpeed(speed);
                if (isFinal) player.endSpeedSlide();
              },
            ),
          ),
        ),
        const ChromeMenuEntry.gap(),
      ],
      for (final step in rule.steps)
        _step(
          step,
          label:
              (menu.hasNames ? strings.speedStep(step) : null) ??
              '${PlayerBarSpeed.format(step)}${menu.suffix}',
          menu: menu,
          isOn: PlayerBarSpeed.isSame(step, reading.menuSpeed),
          onSelected: () => player.pickSpeed(step),
        ),
    ];
  }

  static ChromeMenuEntry _step(
    double step, {
    required String label,
    required PlayerBarMenuSpec menu,
    required bool isOn,
    required VoidCallback onSelected,
  }) => ChromeMenuEntry.action(
    id: 'player-speed-$step',
    label: label,
    icon: switch (menu.stepIcon) {
      _ when !menu.hasIcons => null,
      PlayerBarStepIcon.digits => PlayerBarStepDigits(
        '${PlayerBarSpeed.format(step)}${menu.suffix}',
      ),
      PlayerBarStepIcon.dial => PlayerBarDial(speed: step),
    },
    checked: menu.mark == PlayerBarMenuMark.check ? isOn : null,
    accented: menu.mark == PlayerBarMenuMark.accent && isOn,
    onSelected: onSelected,
  );
}

/// The digits of a speed in the place of an icon, as wide as they are.
class PlayerBarStepDigits extends StatelessWidget {
  /// [digits], with what stands after them.
  const PlayerBarStepDigits(this.digits, {super.key});

  /// Them.
  final String digits;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: theme.size ?? 24,
        child: OverflowBox(
          maxWidth: double.infinity,
          child: Text(
            digits,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: ChromeTypography.of(context).copyWith(
              fontSize: (theme.size ?? 24) * 0.52,
              fontWeight: FontWeight.w700,
              color: theme.color,
            ),
          ),
        ),
      ),
    );
  }
}

/// A dial whose hand stands further round the faster the speed.
class PlayerBarDial extends StatelessWidget {
  /// The dial at [speed].
  const PlayerBarDial({required this.speed, super.key});

  /// The speed it points at.
  final double speed;

  // From down left, over the top, to down right.
  static const double _start = 0.75 * math.pi;
  static const double _sweep = 1.5 * math.pi;
  static const Offset _middle = Offset(12, 13);
  static const double _radius = 9;
  static const double _fastest = 2.5;

  /// The dial's one path: its rim and its hand.
  static ChromeStrokeGlyph glyphOf(double speed) {
    Offset at(double share, double radius) =>
        _middle + Offset.fromDirection(_start + _sweep * share, radius);
    return ChromeStrokeGlyph.polylines([
      [for (var step = 0; step <= 36; step++) at(step / 36, _radius)],
      [_middle, at((speed / _fastest).clamp(0.0, 1.0), 5.5)],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(theme.size ?? 24),
        painter: _DialPainter(speed, theme.color ?? const Color(0xFF000000)),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter(this.speed, this.color);

  final double speed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      PlayerBarDial.glyphOf(speed).paint(canvas, size, color);

  @override
  bool shouldRepaint(_DialPainter oldDelegate) =>
      oldDelegate.speed != speed || oldDelegate.color != color;
}
