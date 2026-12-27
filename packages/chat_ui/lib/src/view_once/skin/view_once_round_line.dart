import 'dart:ui' show lerpDouble;

import 'package:chat_ui/src/view_once/skin/view_once_round_row.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';

/// The line at the foot of a round video on its surface: what is left of it at
/// the start, when it was sent at the end, each in the pill of its row.
class ViewOnceRoundLine extends StatefulWidget {
  /// The line of the surface around it, by the rules of a round's [row].
  const ViewOnceRoundLine({required this.row, this.home, super.key});

  /// The key of the pill that tells when the message was sent.
  static const ValueKey<String> sentKey = ValueKey('view-once-sent');

  /// The rules and the look of the pills.
  final MediaRoundRowPolicy row;

  /// The round's row, whose pill with the time goes along; null draws one of
  /// the request's own label.
  final ViewOnceRoundRow? home;

  @override
  State<ViewOnceRoundLine> createState() => _ViewOnceRoundLineState();
}

class _ViewOnceRoundLineState extends State<ViewOnceRoundLine>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<MediaRoundMotion> _motion = ValueNotifier(
    MediaRoundMotion.rest,
  );
  Duration _ticked = Duration.zero;
  late ViewOnceScope _once;
  bool _hasBegun = false;

  // On its way back it is its row's again.
  bool get _isBack => switch (_once.controller.value) {
    ViewOnceState$Leaving(:final isSpent) => !isSpent,
    _ => false,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _once = ViewOnceScope.of(context);
    if (!_hasBegun) {
      _hasBegun = true;
      // It leaves as it stood in the row.
      _motion.value = _motion.value.advance(
        const Duration(seconds: 1),
        look: widget.row.look.ring,
        isActive: false,
        isPaused: false,
        isHeld: false,
        progress: 0,
        showsBars: _once.request.entry.isOpened,
      );
    }
    if (ChromeMotionScope.of(context).speed.isInstant) {
      _ticker.stop();
      // The bars have taken the dot's place, and stand.
      _advance(const Duration(seconds: 1));
    } else if (!_ticker.isActive) {
      _ticked = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration time) {
    final step = time - _ticked;
    _ticked = time;
    _advance(step);
  }

  void _advance(Duration step) {
    final isBack = _isBack;
    final next = _motion.value.advance(
      step,
      look: widget.row.look.ring,
      isActive: !isBack,
      isPaused: _once.isHeld,
      isHeld: false,
      progress: _once.controller.progress,
      showsBars: !isBack || _once.request.entry.isOpened,
    );
    _motion.value = isBack
        ? next.barsHomeward(1 - _once.open.value.clamp(0.0, 1.0))
        : next;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final request = _once.request;
    final pill = widget.row.look.clock;
    final item = request.entry.item;
    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            bottom: pill.bottom,
            height: pill.height,
            child: AnimatedBuilder(
              animation: _once.open,
              // It stands a little further in at its row.
              builder: (context, child) => Transform.translate(
                offset: Offset(pill.left * (1 - _once.open.value), 0),
                child: child,
              ),
              child: MediaRoundClock(
                item: item,
                contentOpened: request.entry.isOpened,
                policy: widget.row.copyWith(
                  clock: widget.row.clock.copyWith(
                    active: MediaClockForm.remaining,
                    dropsStartedSecond: _once.style.dropsStartedSecond,
                  ),
                ),
                motion: _motion,
              ),
            ),
          ),
          if (widget.home case ViewOnceRoundRow(
            :final time?,
            :final timePlace?,
            :final diameter,
          ))
            ViewOnceRoundTime(
              key: ViewOnceRoundLine.sentKey,
              place: timePlace,
              diameter: diameter,
              bottom: pill.bottom,
              child: time,
            )
          else if (request.timeLabel.isNotEmpty)
            Positioned(
              right: 0,
              bottom: pill.bottom,
              child: _Sent(request.timeLabel, pill),
            ),
        ],
      ),
    );
  }
}

/// The pill of a round's row that tells when it was sent, on its surface: from
/// its [place] in the row to the end of the circle. It lies in a stack over
/// the circle.
class ViewOnceRoundTime extends StatelessWidget {
  /// The pill [child] at [place] in a circle [diameter] wide, [bottom] over
  /// the circle's foot on the surface.
  const ViewOnceRoundTime({
    required this.place,
    required this.diameter,
    required this.bottom,
    required this.child,
    super.key,
  });

  /// Where it is in the row, from the circle's top left corner.
  final Rect place;

  /// How wide the circle is there.
  final double diameter;

  /// How far over the circle's foot it is on the surface.
  final double bottom;

  /// It.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final open = ViewOnceScope.of(context).open;
    return AnimatedBuilder(
      animation: open,
      builder: (context, child) => Positioned(
        right: (diameter - place.right) * (1 - open.value),
        bottom: lerpDouble(diameter - place.bottom, bottom, open.value),
        width: place.width,
        height: place.height,
        child: child!,
      ),
      child: IgnorePointer(child: child),
    );
  }
}

class _Sent extends StatelessWidget {
  const _Sent(this.text, this.look) : super(key: ViewOnceRoundLine.sentKey);

  final String text;
  final MediaRoundClockLook look;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: look.background,
      borderRadius: BorderRadius.circular(look.radius),
    ),
    child: SizedBox(
      height: look.height,
      child: Padding(
        padding: EdgeInsets.only(
          left: look.textLeft,
          top: look.textTop,
          right: look.trailing,
        ),
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          textScaler: TextScaler.noScaling,
          style: ChromeTypography.of(
            context,
          ).copyWith(fontSize: look.textSize, height: 1.17, color: look.color),
        ),
      ),
    ),
  );
}
