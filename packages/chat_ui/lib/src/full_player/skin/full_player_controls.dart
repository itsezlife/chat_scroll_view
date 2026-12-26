import 'dart:async';

import 'package:chat_ui/src/full_player/full_player_seams.dart';
import 'package:chat_ui/src/full_player/full_player_state.dart';
import 'package:chat_ui/src/full_player/skin/full_player_art.dart';
import 'package:chat_ui/src/full_player/skin/full_player_buttons.dart';
import 'package:chat_ui/src/full_player/skin/full_player_frames.dart';
import 'package:chat_ui/src/full_player/skin/full_player_line.dart';
import 'package:chat_ui/src/full_player/skin/full_player_slots.dart';
import 'package:chat_ui/src/full_player/skin/full_player_specs.dart';
import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chat_ui/src/player/skin/player_bar_clock.dart';
import 'package:chat_ui/src/player/skin/player_bar_text_view.dart';
import 'package:chat_ui/src/player/skin/player_speed_control.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackItem;

/// The full player's block of controls: the track, its line with the times,
/// and the row of buttons.
class FullPlayerControls extends StatefulWidget {
  /// The block of [view].
  const FullPlayerControls({
    required this.view,
    this.slots = const FullPlayerSlots(),
    this.onCover,
    this.hidesCover = false,
    super.key,
  });

  /// What it shows and takes what the user does.
  final FullPlayerView view;

  /// The parts the host draws.
  final FullPlayerSlots slots;

  /// Hears a press on the picture, with where it is on the screen.
  final ValueChanged<Rect>? onCover;

  /// Whether the picture is out of its place now, shown large.
  final bool hidesCover;

  @override
  State<FullPlayerControls> createState() => _FullPlayerControlsState();
}

class _FullPlayerControlsState extends State<FullPlayerControls> {
  late final PlayerBarClock _clock = PlayerBarClock(widget.view.full);

  @override
  void didUpdateWidget(FullPlayerControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    _clock.player = widget.view.full;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.isMuted = !TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final spec = view.style.controls;
    return ValueListenableBuilder(
      valueListenable: view.full.factsOf(view.shown.item),
      builder: (context, facts, _) => SizedBox(
        height: spec.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final frame = FullPlayerControlsFrame.at(
              spec,
              width: constraints.maxWidth,
              hasCover: FullPlayerArt.coverOf(facts) != null,
              totalWidth: _totalWidth(context),
              direction: Directionality.of(context),
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (final MapEntry(key: part, value: rect)
                    in frame.rects.entries)
                  if (_stock(context, part, facts) case final stock?)
                    Positioned.fromRect(
                      key: ValueKey(part),
                      rect: rect,
                      child:
                          widget.slots.parts[part]?.call(
                            context,
                            view,
                            stock,
                          ) ??
                          stock,
                    ),
              ],
            );
          },
        ),
      ),
    );
  }

  TextStyle _timeStyle(BuildContext context) {
    final spec = widget.view.style.controls.time;
    return ChromeTypography.of(context).copyWith(
      fontSize: spec.size,
      fontWeight: spec.weight,
      height: spec.height / spec.size,
      color: ChromeThemeScope.fullPlayerOf(context).second,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  String _totalOf(BuildContext context, Duration position) {
    final spec = widget.view.style.controls.time;
    final length = widget.view.shown.duration;
    if (length == null) return spec.unknown;
    final say = ChromeStringsScope.mediaOf(context).duration;
    if (!spec.countsDown) return say(length);
    final left = length - position;
    return '-${say(left < Duration.zero ? Duration.zero : left)}';
  }

  /// The widest the second time gets, so that the button beside it stands.
  double _totalWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: _totalOf(context, Duration.zero),
        style: _timeStyle(context),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble();
  }

  Widget? _stock(
    BuildContext context,
    FullPlayerPart part,
    PlayerBarFacts? facts,
  ) {
    final view = widget.view;
    final shown = view.shown;
    final spec = view.style.controls;
    bool has(FullPlayerControl control) => shown.controls.contains(control);
    FullPlayerButtonSpec? button(FullPlayerPart part) {
      for (final one in [...spec.transport.buttons, ?spec.action?.button]) {
        if (one.part == part) return one;
      }
      return null;
    }

    return switch (part) {
      FullPlayerPart.cover => _cover(context, facts),
      FullPlayerPart.title => _line(context, facts, 0),
      FullPlayerPart.second => _line(context, facts, 1),
      FullPlayerPart.line => FullPlayerLine(view: view, clock: _clock),
      FullPlayerPart.elapsed => _time(
        Alignment.centerLeft,
        (context, position) =>
            ChromeStringsScope.mediaOf(context).duration(position),
      ),
      FullPlayerPart.total => _time(Alignment.centerRight, _totalOf),
      FullPlayerPart.speed =>
        !has(FullPlayerControl.speed)
            ? null
            // The line's room reaches under it: a press on it is its own.
            : Listener(
                behavior: HitTestBehavior.opaque,
                child: PlayerSpeedControl(
                  player: view.full,
                  speed: shown.speed,
                  spec: spec.time.speed,
                  look: spec.speed,
                  menu: view.style.speedMenu ?? view.style.menu,
                  hint: view.style.hint,
                  entries: switch (widget.slots.speedEntries) {
                    final entries? => (context, stock) => entries(
                      context,
                      view,
                      stock,
                    ),
                    _ => null,
                  },
                  hintBuilder: switch (widget.slots.hint) {
                    final hint? => (context, stock) => hint(
                      context,
                      view,
                      stock,
                    ),
                    _ => null,
                  },
                ),
              ),
      FullPlayerPart.modes || FullPlayerPart.order || FullPlayerPart.repeat =>
        switch (part) {
              FullPlayerPart.order => has(FullPlayerControl.order),
              FullPlayerPart.repeat => has(FullPlayerControl.repeat),
              _ =>
                has(FullPlayerControl.order) || has(FullPlayerControl.repeat),
            }
            ? FullPlayerModeButton(
                view: view,
                spec: button(part)!,
                slots: widget.slots,
              )
            : null,
      FullPlayerPart.previous =>
        has(FullPlayerControl.previous)
            ? FullPlayerStepButton(
                view: view,
                spec: button(part)!,
                isForward: false,
              )
            : null,
      FullPlayerPart.next =>
        has(FullPlayerControl.next)
            ? FullPlayerStepButton(
                view: view,
                spec: button(part)!,
                isForward: true,
              )
            : null,
      FullPlayerPart.toggle => FullPlayerToggleButton(
        view: view,
        spec: button(part)!,
      ),
      FullPlayerPart.actions =>
        shown.actions.isEmpty &&
                shown.cast is PlayerCastState$Unavailable &&
                widget.slots.actionEntries == null
            ? null
            : FullPlayerActionsButton(
                view: view,
                item: shown.item,
                spec: button(part)!,
                slots: widget.slots,
              ),
    };
  }

  Widget _time(
    Alignment alignment,
    String Function(BuildContext context, Duration position) say,
  ) => ExcludeSemantics(
    child: MediaQuery.withNoTextScaling(
      child: PlayerSeconds(
        clock: _clock,
        builder: (context, position) => OverflowBox(
          alignment: alignment,
          maxWidth: double.infinity,
          child: Text(
            say(context, position),
            maxLines: 1,
            style: _timeStyle(context),
          ),
        ),
      ),
    ),
  );

  Widget? _line(BuildContext context, PlayerBarFacts? facts, int index) {
    final shown = widget.view.shown;
    final spec = widget.view.style.controls.head;
    final lines = shown.text.lines;
    if (lines.length <= index) return null;
    final line = lines[index];
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final isTitle = index == 0;
    final style = ChromeTypography.of(context).copyWith(
      fontSize: isTitle ? spec.titleSize : spec.secondSize,
      fontWeight: isTitle ? spec.titleWeight : spec.secondWeight,
      color: isTitle ? tokens.title : tokens.second,
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: spec.maxScale,
      child: OverflowBox(
        alignment: AlignmentDirectional.topStart,
        maxHeight: double.infinity,
        child: Builder(
          builder: (context) => PlayerBarSwitchingLine(
            words: PlayerBarWords.of(
              line,
              (word) => word.say(
                ChromeStringsScope.playerOf(context),
                now: DateTime.now(),
                use24h: MediaQuery.alwaysUse24HourFormatOf(context),
                time: '',
              ),
            ),
            of: shown.item.key,
            cutsMiddle: line.cutsMiddle,
            style: style,
            strong: style,
            motion: spec.textSwitch,
          ),
        ),
      ),
    );
  }

  Widget _cover(BuildContext context, PlayerBarFacts? facts) {
    final view = widget.view;
    final spec = view.style.controls.head;
    final canOpen =
        FullPlayerArt.coverOf(facts) != null || widget.slots.art != null;
    return FullPlayerCoverSwitcher(
      of: view.shown.item,
      motion: spec.coverSwitch,
      child: Builder(
        builder: (context) => Semantics(
          button: canOpen,
          label: canOpen
              ? ChromeStringsScope.fullPlayerOf(context).showCover
              : null,
          child: ChromeInk(
            color: ChromeThemeScope.fullPlayerOf(context).ink,
            borderRadius: BorderRadius.circular(spec.coverRadius),
            onTap: !canOpen || widget.onCover == null
                ? null
                : () {
                    final box = context.findRenderObject()! as RenderBox;
                    widget.onCover!(box.localToGlobal(Offset.zero) & box.size);
                  },
            child: Visibility.maintain(
              visible: !widget.hidesCover,
              child: FullPlayerArt(
                item: view.shown.item,
                facts: facts,
                extent: spec.cover,
                radius: spec.coverRadius,
                slot: widget.slots.art,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets the picture of one track give way to the next's.
class FullPlayerCoverSwitcher extends StatefulWidget {
  /// The picture [child] of the track [of].
  const FullPlayerCoverSwitcher({
    required this.of,
    required this.motion,
    required this.child,
    super.key,
  });

  /// The track.
  final PlaybackItem of;

  /// How; null for at once.
  final FullPlayerCoverSwitch? motion;

  /// The picture.
  final Widget child;

  @override
  State<FullPlayerCoverSwitcher> createState() =>
      FullPlayerCoverSwitcherState();
}

/// The state of a [FullPlayerCoverSwitcher].
class FullPlayerCoverSwitcherState extends State<FullPlayerCoverSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(
    vsync: this,
    value: 1,
  );
  Widget? _old;

  /// The two pictures now.
  FullPlayerCoverSwitchFrame? get frame => switch (widget.motion) {
    final motion? when _old != null => FullPlayerCoverSwitchFrame.at(
      motion,
      motion.half * (2 * _run.value),
    ),
    _ => null,
  };

  @override
  void initState() {
    super.initState();
    _run.addStatusListener((status) {
      if (status.isCompleted && mounted) setState(() => _old = null);
    });
  }

  @override
  void didUpdateWidget(FullPlayerCoverSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.of.key == widget.of.key) return;
    final motion = widget.motion;
    if (motion == null || MediaQuery.disableAnimationsOf(context)) {
      _old = null;
      return;
    }
    _old = oldWidget.child;
    _run.duration = ChromeMotionScope.of(context).speed.scale(motion.half * 2);
    unawaited(_run.forward(from: 0));
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, _) {
      final now = frame;
      Widget drawn(Widget child, double scale, double alpha, Key key) =>
          KeyedSubtree(
            key: key,
            child: Opacity(
              opacity: alpha,
              child: Transform.scale(scale: scale, child: child),
            ),
          );
      return Stack(
        fit: StackFit.expand,
        children: [
          if (_old case final old?)
            IgnorePointer(
              child: drawn(
                old,
                now!.oldScale,
                now.oldAlpha,
                const ValueKey('old'),
              ),
            ),
          drawn(
            widget.child,
            now?.newScale ?? 1,
            now?.newAlpha ?? 1,
            ValueKey(widget.of.key),
          ),
        ],
      );
    },
  );
}
