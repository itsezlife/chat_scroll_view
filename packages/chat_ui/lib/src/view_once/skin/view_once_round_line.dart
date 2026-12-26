import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';

/// The line at the foot of a round video on its surface: what is left of it at
/// the start, when it was sent at the end, each in the pill of its row.
class ViewOnceRoundLine extends StatefulWidget {
  /// The line of the surface around it, by the rules of a round's [row].
  const ViewOnceRoundLine({required this.row, super.key});

  /// The key of the pill that tells when the message was sent.
  static const ValueKey<String> sentKey = ValueKey('view-once-sent');

  /// The rules and the look of the pills.
  final MediaRoundRowPolicy row;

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _once = ViewOnceScope.of(context);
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

  void _advance(Duration step) => _motion.value = _motion.value.advance(
    step,
    look: widget.row.look.ring,
    isActive: true,
    isPaused: _once.isHeld,
    isHeld: false,
    progress: _once.controller.progress,
    showsBars: true,
  );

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
      child: Padding(
        padding: EdgeInsets.only(bottom: pill.bottom),
        child: Row(
          textDirection: TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(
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
            if (request.timeLabel.isNotEmpty) _Sent(request.timeLabel, pill),
          ],
        ),
      ),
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
