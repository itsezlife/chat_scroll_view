import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The band an archive pull opens at the list's top while it pulls the
/// hidden archive row into view: opaque, as tall as its parent (the row's
/// visible share, plus how far the list is pulled past the row's top).
///
/// It paints the list's colour, then the pull's grey; a pill track
/// ([trackWidth] wide, [trackStart] from the start, [trackInset] from the
/// band's top and bottom); a white circle ([arrowRadius]) with an arrow,
/// [arrowBottom] over the band's bottom; and the words "pull" or "release"
/// ([wordsSize], bold, white) centred across the width, [wordsBottom] over
/// the band's bottom. The track, the circle and the words come in over the
/// band's first [fadeIn].
///
/// Armed ([armed]), a circle of the armed colour grows from the arrow over
/// the band ([ChromeArchiveTiming.pullArm]), the arrow turns to point up
/// ([ChromeArchiveTiming.pullArrow]) and the words swap
/// ([ChromeArchiveTiming.pullWords]); disarmed, each goes back. [leaving]
/// fades the band as the row is revealed under it
/// ([ChromeArchiveTiming.pullOut]).
class ChatListArchivePullCover extends StatefulWidget {
  /// The band of a pull, [armed] or not.
  const ChatListArchivePullCover({
    required this.armed,
    this.leaving = false,
    super.key,
  });

  /// Whether the pull is armed: released now, it reveals the row.
  final bool armed;

  /// Whether the row is being revealed: the band goes.
  final bool leaving;

  /// The arrow's circle radius.
  static const double arrowRadius = 9;

  /// From the band's start to the arrow's circle and the track.
  static const double trackStart = 28;

  /// The track's width: the circle's diameter.
  static const double trackWidth = arrowRadius * 2;

  /// The track's room from the band's top and bottom.
  static const double trackInset = 8;

  /// From the band's bottom to the arrow's centre.
  static const double arrowBottom = trackInset + arrowRadius;

  /// The band's height over which the track, the circle and the words come
  /// in: the circle with its room.
  static const double fadeIn = trackWidth + trackInset * 2;

  /// The words' size.
  static const double wordsSize = 16;

  /// From the band's bottom to the words' bottom.
  static const double wordsBottom = 11;

  /// The track's white, as a share of opaque.
  static const double trackOpacity = 0.4;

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
    final words = ChromeTypography.of(context).copyWith(
      fontSize: ChatListArchivePullCover.wordsSize,
      fontWeight: FontWeight.w600,
      color: const Color(0xFFFFFFFF),
      height: 1.2,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final come = (height / ChatListArchivePullCover.fadeIn).clamp(0.0, 1.0);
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
                          under: tokens.background,
                          fill: tokens.archivePull,
                          armed: tokens.archivePullArmed,
                          arm: arm,
                          turn: turn,
                          come: come,
                        ),
                      ),
                    ),
                    for (final (text, share) in [
                      (strings.pullDown, 1 - swap),
                      (strings.release, swap),
                    ])
                      if (share * come > 0)
                        Positioned(
                          left: ChatListArchivePullCover.trackStart * 2,
                          right: ChatListArchivePullCover.trackStart * 2,
                          bottom: ChatListArchivePullCover.wordsBottom,
                          child: Opacity(
                            opacity: share * come,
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
                                child: Text(
                                  text,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: words,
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

// The band: the list's colour, the grey, the armed circle growing from the
// arrow by [arm], the track, the white circle and the arrow in it turned by
// [turn] (down at 0, up at 1); the track and the circle come in by [come].
final class _PullPainter extends CustomPainter {
  const _PullPainter({
    required this.under,
    required this.fill,
    required this.armed,
    required this.arm,
    required this.turn,
    required this.come,
  });

  final Color under;
  final Color fill;
  final Color armed;
  final double arm;
  final double turn;
  final double come;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = ChatListArchivePullCover.arrowRadius;
    final band = Offset.zero & size;
    // Opaque whatever the fill: the band covers the row it reveals.
    canvas
      ..drawRect(band, Paint()..color = under.withValues(alpha: 1))
      ..drawRect(band, Paint()..color = fill);
    final centre = Offset(
      ChatListArchivePullCover.trackStart + radius,
      size.height - ChatListArchivePullCover.arrowBottom,
    );
    if (arm > 0) {
      // Far enough to cover the band's farthest corner.
      final reach = [
        Offset.zero,
        Offset(size.width, 0),
        Offset(0, size.height),
        Offset(size.width, size.height),
      ].map((corner) => (corner - centre).distance).reduce(math.max);
      canvas.drawCircle(centre, reach * arm, Paint()..color = armed);
    }
    if (size.height > ChatListArchivePullCover.fadeIn) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          ChatListArchivePullCover.trackStart,
          ChatListArchivePullCover.trackInset,
          ChatListArchivePullCover.trackStart +
              ChatListArchivePullCover.trackWidth,
          size.height - ChatListArchivePullCover.trackInset,
          const Radius.circular(radius),
        ),
        Paint()
          ..color = const Color(
            0xFFFFFFFF,
          ).withValues(alpha: ChatListArchivePullCover.trackOpacity * come),
      );
    }
    canvas
      ..drawCircle(
        centre,
        radius,
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: come),
      )
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(math.pi * turn)
      ..drawPath(
        _arrow,
        Paint()..color = Color.lerp(fill, armed, arm)!.withValues(alpha: come),
      )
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
      old.under != under ||
      old.fill != fill ||
      old.armed != armed ||
      old.arm != arm ||
      old.turn != turn ||
      old.come != come;
}
