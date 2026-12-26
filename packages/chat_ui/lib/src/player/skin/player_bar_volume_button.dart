import 'dart:async';

import 'package:chat_ui/src/player/skin/player_bar_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackVolume;

/// The volume button of the player bar's row: a press mutes, a pointer that
/// rests on it opens the slider under it.
class PlayerBarVolumeButton extends StatefulWidget {
  /// The button of [view] in the room of [spec].
  const PlayerBarVolumeButton({
    required this.view,
    required this.spec,
    super.key,
  });

  /// What it is of.
  final PlayerBarView view;

  /// Its size.
  final PlayerBarPartSpec spec;

  @override
  State<PlayerBarVolumeButton> createState() => _PlayerBarVolumeButtonState();
}

class _PlayerBarVolumeButtonState extends State<PlayerBarVolumeButton>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  late final AnimationController _shown;
  Timer? _leaving;

  PlayerBarVolumeSpec get _spec => widget.view.style.volume;

  @override
  void initState() {
    super.initState();
    _shown = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status.isDismissed) _portal.hide();
      });
  }

  @override
  void dispose() {
    _leaving?.cancel();
    _shown.dispose();
    super.dispose();
  }

  void _over() {
    _leaving?.cancel();
    _shown.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(_spec.fade.duration);
    _portal.show();
    _shown.forward();
  }

  // A drag that leaves the box keeps it: it goes once it is let go.
  bool _isDragged = false;

  void _left() {
    _leaving?.cancel();
    if (_isDragged) return;
    _leaving = Timer(_spec.leaveAfter, _shown.reverse);
  }

  static bool _isSilent(PlaybackVolume volume) =>
      volume.isMuted || volume.level <= 0;

  @override
  Widget build(BuildContext context) {
    final bar = widget.view.bar;
    final tokens = ChromeThemeScope.playerBarOf(context);
    final strings = ChromeStringsScope.playerControlsOf(context);
    return MouseRegion(
      onEnter: (_) => _over(),
      onExit: (_) => _left(),
      opaque: false,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: _overlay,
        child: ValueListenableBuilder(
          valueListenable: bar.volume,
          builder: (context, volume, _) => PlayerBarButton(
            spec: widget.spec,
            label: volume.isMuted ? strings.unmute : strings.mute,
            // By what it is at the press: a burst comes before the next frame.
            onTap: () => bar.setMuted(isMuted: !bar.volume.value.isMuted),
            child: ChromeIcon(
              _isSilent(volume)
                  ? ChromeIconId.muted
                  : volume.level < _spec.lowUnder
                  ? ChromeIconId.volumeLow
                  : ChromeIconId.volumeHigh,
              size: widget.spec.glyph,
              color: tokens.icon,
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlay(BuildContext overlay) {
    final button = context.findRenderObject();
    final page = Overlay.of(context).context.findRenderObject();
    if (button is! RenderBox || page is! RenderBox || !button.hasSize) {
      return const SizedBox.shrink();
    }
    final at = button.localToGlobal(
      button.size.bottomCenter(Offset.zero),
      ancestor: page,
    );
    return Positioned(
      left: at.dx - _spec.box.width / 2,
      top: at.dy,
      child: FadeTransition(
        opacity: CurvedAnimation(parent: _shown, curve: _spec.fade.curve),
        child: MouseRegion(
          onEnter: (_) => _over(),
          onExit: (_) => _left(),
          child: ChromeTextRoot(
            child: PlayerBarVolumeSlider(
              view: widget.view,
              onDrag: ({required isOn}) {
                _isDragged = isOn;
                if (!isOn) _left();
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// An upright slider of the volume in a box of its own.
class PlayerBarVolumeSlider extends StatelessWidget {
  /// The slider of [view]'s bar; [onDrag] hears a drag begin and end.
  const PlayerBarVolumeSlider({required this.view, this.onDrag, super.key});

  /// How much a screen reader's step changes.
  static const double step = 0.1;

  /// What it is of.
  final PlayerBarView view;

  /// Hears a drag begin and end.
  final void Function({required bool isOn})? onDrag;

  @override
  Widget build(BuildContext context) {
    final PlayerBarView(:bar, :style) = view;
    final spec = style.volume;
    final palette = ChromeThemeScope.paletteOf(context);
    final tokens = ChromeThemeScope.playerBarOf(context);

    void set(double level) {
      if (bar.volume.value.isMuted) bar.setMuted(isMuted: false);
      bar.setVolume(level.clamp(0, bar.loudest));
    }

    void setAt(Offset at) {
      final foot = (spec.box.height + spec.length) / 2;
      set((foot - at.dy) / spec.length * bar.loudest);
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(spec.radius),
        boxShadow: const ClassicMenuLook().shadowsOf(palette),
      ),
      child: ValueListenableBuilder(
        valueListenable: bar.volume,
        builder: (context, volume, _) {
          final level = volume.isMuted ? 0.0 : volume.level;
          String percent(double level) =>
              '${(level.clamp(0, bar.loudest) * 100).round()}%';
          return Semantics(
            slider: true,
            label: ChromeStringsScope.playerControlsOf(context).volume,
            value: percent(level),
            increasedValue: percent(level + step),
            decreasedValue: percent(level - step),
            onIncrease: () => set(level + step),
            onDecrease: () => set(level - step),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragDown: (details) {
                onDrag?.call(isOn: true);
                setAt(details.localPosition);
              },
              onVerticalDragUpdate: (details) => setAt(details.localPosition),
              onVerticalDragEnd: (_) => onDrag?.call(isOn: false),
              onVerticalDragCancel: () => onDrag?.call(isOn: false),
              child: CustomPaint(
                size: spec.box,
                painter: _VolumePainter(
                  share: level / bar.loudest,
                  spec: spec,
                  line: tokens.active,
                  track: tokens.track,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _VolumePainter extends CustomPainter {
  const _VolumePainter({
    required this.share,
    required this.spec,
    required this.line,
    required this.track,
  });

  final double share;
  final PlayerBarVolumeSpec spec;
  final Color line;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = (size.height + spec.length) / 2;
    final middle = size.width / 2;
    final at = foot - spec.length * share.clamp(0.0, 1.0);
    void bar(double top, Color color) => canvas.drawRRect(
      RRect.fromLTRBR(
        middle - spec.track / 2,
        top,
        middle + spec.track / 2,
        foot,
        Radius.circular(spec.track / 2),
      ),
      Paint()..color = color,
    );
    bar(foot - spec.length, track);
    bar(at, line);
    canvas.drawCircle(Offset(middle, at), spec.knob / 2, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_VolumePainter oldDelegate) =>
      oldDelegate.share != share ||
      oldDelegate.spec != spec ||
      oldDelegate.line != line ||
      oldDelegate.track != track;
}
