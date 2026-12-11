import 'dart:math' as math;

import 'package:chat_ui/src/chat_list/chat_list_cell_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// What an archive pull draws over the hidden archive row while the list
/// pulls it into view: the row's space in grey, an arrow in a white circle
/// over the avatar's place, and the words "pull" or "release".
///
/// Armed ([armed]), a blue circle grows from the arrow over the row
/// ([ChromeArchiveTiming.pullArm]), the arrow turns to point up
/// ([ChromeArchiveTiming.pullArrow]) and the words swap
/// ([ChromeArchiveTiming.pullWords]); disarmed, each goes back. [leaving]
/// fades it as the row is revealed ([ChromeArchiveTiming.pullOut]).
///
/// [shown] is how far the row is in view from its bottom edge: the arrow
/// and the words sit in the middle of that part, and in the row's middle
/// once it is all in view. Sized by its parent (the row's box).
class ChatListArchivePullCover extends StatefulWidget {
  /// The cover of a row [shown] that far into view.
  const ChatListArchivePullCover({
    required this.shown,
    required this.armed,
    this.leaving = false,
    this.style = ChatListCellStyle.$Android,
    super.key,
  });

  /// How far the row is in view, from its bottom edge.
  final double shown;

  /// Whether the pull is armed: released now, it reveals the row.
  final bool armed;

  /// Whether the row is being revealed: the cover goes.
  final bool leaving;

  /// The row's look: where the avatar and the text start.
  final ChatListCellStyle style;

  /// The arrow's circle radius.
  static const double arrowRadius = 9;

  /// The words' size.
  static const double wordsSize = 16;

  @override
  State<ChatListArchivePullCover> createState() =>
      _ChatListArchivePullCoverState();
}

class _ChatListArchivePullCoverState extends State<ChatListArchivePullCover>
    with TickerProviderStateMixin {
  late final AnimationController _arm = AnimationController(
    vsync: this,
    value: widget.armed ? 1 : 0,
  );
  late final AnimationController _arrow = AnimationController(
    vsync: this,
    value: widget.armed ? 1 : 0,
  );
  late final AnimationController _words = AnimationController(
    vsync: this,
    value: widget.armed ? 1 : 0,
  );
  late final AnimationController _out = AnimationController(
    vsync: this,
    value: widget.leaving ? 1 : 0,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final speed = ChromeMotionScope.of(context).speed;
    _arm.duration = speed.scale(ChromeArchiveTiming.pullArm.duration);
    _arrow.duration = speed.scale(ChromeArchiveTiming.pullArrow.duration);
    _words.duration = speed.scale(ChromeArchiveTiming.pullWords.duration);
    _out.duration = speed.scale(ChromeArchiveTiming.pullOut.duration);
  }

  @override
  void didUpdateWidget(ChatListArchivePullCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.armed != widget.armed) {
      for (final controller in [_arm, _arrow, _words]) {
        if (widget.armed) {
          controller.forward();
        } else {
          controller.reverse();
        }
      }
    }
    if (oldWidget.leaving != widget.leaving) {
      if (widget.leaving) {
        _out.forward();
      } else {
        _out.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _arm.dispose();
    _arrow.dispose();
    _words.dispose();
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    final strings = ChromeStringsScope.chatListOf(context).archive;
    final style = widget.style;
    final words = ChromeTypography.of(context).copyWith(
      fontSize: ChatListArchivePullCover.wordsSize,
      fontWeight: FontWeight.w500,
      color: const Color(0xFFFFFFFF),
      height: 1.2,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final shown = widget.shown.clamp(0.0, height);
        final middle = height - shown / 2;
        final arrowX = style.avatarStart + style.avatarSize / 2;
        return AnimatedBuilder(
          animation: Listenable.merge([_arm, _arrow, _words, _out]),
          builder: (context, _) {
            final arm = ChromeArchiveTiming.pullArm.curve.transform(_arm.value);
            final turn = ChromeArchiveTiming.pullArrow.curve.transform(
              _arrow.value,
            );
            final swap = ChromeArchiveTiming.pullWords.curve.transform(
              _words.value,
            );
            final out = ChromeArchiveTiming.pullOut.curve.transform(_out.value);
            return Opacity(
              opacity: 1 - out,
              child: ClipRect(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _PullPainter(
                          fill: tokens.archivePull,
                          armed: tokens.archivePullArmed,
                          arm: arm,
                          turn: turn,
                          centre: Offset(arrowX, middle),
                        ),
                      ),
                    ),
                    for (final (text, share) in [
                      (strings.pullDown, 1 - swap),
                      (strings.release, swap),
                    ])
                      if (share > 0)
                        Positioned(
                          left: style.textStart,
                          right: style.endInset,
                          top: middle - ChatListArchivePullCover.wordsSize,
                          height: ChatListArchivePullCover.wordsSize * 2,
                          child: Opacity(
                            opacity: share,
                            child: Transform.translate(
                              // The words leave upwards and come from below.
                              offset: Offset(
                                0,
                                identical(text, strings.release)
                                    ? 8 * (1 - share)
                                    : -8 * (1 - share),
                              ),
                              child: Transform.scale(
                                scale: 0.8 + 0.2 * share,
                                alignment: AlignmentDirectional.centerStart,
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    text,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: words,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// The grey row, the blue circle growing from the arrow by [arm], the white
// circle and the arrow in it turned by [turn] (down at 0, up at 1).
final class _PullPainter extends CustomPainter {
  const _PullPainter({
    required this.fill,
    required this.armed,
    required this.arm,
    required this.turn,
    required this.centre,
  });

  final Color fill;
  final Color armed;
  final double arm;
  final double turn;
  final Offset centre;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = fill);
    if (arm > 0) {
      // Far enough to cover the row's farthest corner.
      final reach = [
        Offset.zero,
        Offset(size.width, 0),
        Offset(0, size.height),
        Offset(size.width, size.height),
      ].map((corner) => (corner - centre).distance).reduce(math.max);
      canvas.drawCircle(centre, reach * arm, Paint()..color = armed);
    }
    canvas.drawCircle(
      centre,
      ChatListArchivePullCover.arrowRadius,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(math.pi * turn)
      ..drawPath(_arrow, Paint()..color = Color.lerp(fill, armed, arm)!)
      ..restore();
  }

  // A down arrow as one closed outline, centred on the origin: a shaft and
  // a head, filled, so nothing overlaps.
  static final Path _arrow = Path()
    ..moveTo(-0.9, -5)
    ..lineTo(0.9, -5)
    ..lineTo(0.9, 1.6)
    ..lineTo(3.6, -1.1)
    ..lineTo(4.9, 0.2)
    ..lineTo(0, 5.1)
    ..lineTo(-4.9, 0.2)
    ..lineTo(-3.6, -1.1)
    ..lineTo(-0.9, 1.6)
    ..close();

  @override
  bool shouldRepaint(_PullPainter old) =>
      old.fill != fill ||
      old.armed != armed ||
      old.arm != arm ||
      old.turn != turn ||
      old.centre != centre;
}
