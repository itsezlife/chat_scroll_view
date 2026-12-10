import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The online dot over a chat list row's avatar ([child]): shown while
/// [online], in the chat list's tokens.
///
/// A dot of radius [dotRadius] in `ChatListTokens.onlineDot` inside a ring
/// of radius [ringRadius] in `ChatListTokens.onlineRing` (the row's
/// background, cutting it out of the avatar), centred [endInset] in from
/// the avatar's end edge and [bottomInset] up from its bottom, mirrored in
/// a right-to-left row. The offsets stay the same whatever the avatar's
/// size. Both grow from the centre and shrink back together over
/// [ChromePresenceTiming.onlineDot]; the first build shows the state as it
/// is, without motion, and a row rebound to another chat (keyed by it)
/// starts afresh.
///
/// Who gets a dot (a direct chat with a user, not the user's saved chat,
/// not a bot) is the host's rule; this draws it.
class ChatListOnlineDot extends StatefulWidget {
  /// [child] with the dot while [online].
  const ChatListOnlineDot({
    required this.online,
    required this.child,
    super.key,
  });

  /// Whether the dot shows.
  final bool online;

  /// The avatar.
  final Widget child;

  /// The green dot's radius: 5.
  static const double dotRadius = 5;

  /// The ring's radius: 7.
  static const double ringRadius = 7;

  /// The centre's inset from the avatar's end edge: 6.
  static const double endInset = 6;

  /// The centre's inset from the avatar's bottom: 8.
  static const double bottomInset = 8;

  @override
  State<ChatListOnlineDot> createState() => _ChatListOnlineDotState();
}

class _ChatListOnlineDotState extends State<ChatListOnlineDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$scale = AnimationController(
    vsync: this,
    value: widget.online ? 1 : 0,
  );

  @override
  void didUpdateWidget(ChatListOnlineDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.online == widget.online) return;
    final spec = ChromePresenceTiming.onlineDot.withSpeed(
      ChromeMotionScope.of(context).speed,
    );
    final target = widget.online ? 1.0 : 0.0;
    if (spec.duration == Duration.zero) {
      _$scale.value = target;
    } else {
      _$scale.animateTo(target, duration: spec.duration, curve: spec.curve);
    }
  }

  @override
  void dispose() {
    _$scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    return CustomPaint(
      foregroundPainter: _OnlineDotPainter(
        scale: _$scale,
        ring: tokens.onlineRing,
        dot: tokens.onlineDot,
        rtl: Directionality.of(context) == TextDirection.rtl,
      ),
      child: widget.child,
    );
  }
}

class _OnlineDotPainter extends CustomPainter {
  _OnlineDotPainter({
    required this.scale,
    required this.ring,
    required this.dot,
    required this.rtl,
  }) : super(repaint: scale);

  final Animation<double> scale;
  final Color ring;
  final Color dot;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final t = scale.value;
    if (t <= 0) return;
    final centre = Offset(
      rtl
          ? ChatListOnlineDot.endInset
          : size.width - ChatListOnlineDot.endInset,
      size.height - ChatListOnlineDot.bottomInset,
    );
    // Two discs, the ring's under the dot: a fill over a fill, so no seam
    // of the avatar shows between them.
    canvas
      ..drawCircle(
        centre,
        ChatListOnlineDot.ringRadius * t,
        Paint()..color = ring,
      )
      ..drawCircle(
        centre,
        ChatListOnlineDot.dotRadius * t,
        Paint()..color = dot,
      );
  }

  @override
  bool shouldRepaint(_OnlineDotPainter oldDelegate) =>
      oldDelegate.scale != scale ||
      oldDelegate.ring != ring ||
      oldDelegate.dot != dot ||
      oldDelegate.rtl != rtl;
}
