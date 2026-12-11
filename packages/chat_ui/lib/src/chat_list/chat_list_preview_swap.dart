import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A chat list row's preview line giving way to a send action and back.
///
/// While [activity] is given it shows in the preview's place: the preview
/// fades out moving [shift] one way as the activity fades in from [shift]
/// the other way, over [ChromePresenceTiming.rowActivity] (linear, one
/// clock for both). Which way depends on what changed:
///
/// - an activity starting over the same top [message] pushes the preview
///   up and rises from below; ending, it goes back down and the preview
///   comes back from above;
/// - an activity ended by a new top message is pushed up by it, the new
///   preview rising from below. When the activity ends first, the line
///   waits up to [ChromePresenceTiming.rowActivityWait] for that message
///   before it moves.
///
/// The preview keeps the line's size; the activity lies over it. The first
/// build shows the current state without motion. A row rebound to another
/// chat should be keyed by the chat, so it starts afresh.
class ChatListPreviewSwap extends StatefulWidget {
  /// The line showing [preview], or [activity] when given.
  const ChatListPreviewSwap({
    required this.preview,
    this.activity,
    this.message,
    super.key,
  });

  /// The top message's preview.
  final Widget preview;

  /// The send action shown in its place; null for none.
  final Widget? activity;

  /// The top message's identity: a change tells that a new message came.
  final Object? message;

  /// How far each line moves on its way in or out: 14.
  static const double shift = 14;

  @override
  State<ChatListPreviewSwap> createState() => _ChatListPreviewSwapState();
}

class _ChatListPreviewSwapState extends State<ChatListPreviewSwap>
    with SingleTickerProviderStateMixin {
  // 0 shows the preview, 1 the activity. Made on the first activity: most
  // rows never show one.
  AnimationController? _$progress;
  Widget? _shownActivity;
  bool _outToTop = true;
  Timer? _$wait;
  Object? _message;

  AnimationController get _progress =>
      _$progress ??= AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _shownActivity = widget.activity;
    _message = widget.message;
    if (widget.activity != null) _progress.value = 1;
  }

  @override
  void didUpdateWidget(ChatListPreviewSwap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final had = oldWidget.activity != null;
    final has = widget.activity != null;
    final newMessage = widget.message != _message;
    _message = widget.message;
    if (widget.activity case final activity?) _shownActivity = activity;

    if (has) {
      _$wait?.cancel();
      _$wait = null;
      if (!had) {
        _outToTop = !newMessage;
        _drive(1);
      }
      return;
    }
    if (had) {
      if (newMessage) {
        _outToTop = false;
        _drive(0);
      } else {
        // The message that ended it may be a moment behind.
        _outToTop = true;
        _$wait = Timer(ChromePresenceTiming.rowActivityWait, () {
          _$wait = null;
          if (mounted) _drive(0);
        });
      }
      return;
    }
    if (_$wait != null && newMessage) {
      _$wait?.cancel();
      _$wait = null;
      _outToTop = false;
      _drive(0);
    }
  }

  void _drive(double target) {
    final progress = _progress;
    final spec = ChromePresenceTiming.rowActivity.withSpeed(
      ChromeMotionScope.of(context).speed,
    );
    if (spec.duration == Duration.zero) {
      progress.value = target;
    } else {
      progress.animateTo(target, duration: spec.duration, curve: spec.curve);
    }
    setState(() {});
  }

  @override
  void dispose() {
    _$wait?.cancel();
    _$progress?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // One tree with or without a clock, so the preview keeps its state when
    // the first activity comes.
    final progress = _$progress ?? const AlwaysStoppedAnimation<double>(0);
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final t = progress.value;
        const shift = ChatListPreviewSwap.shift;
        final previewY = _outToTop ? -shift * t : shift * t;
        final activityY = _outToTop ? shift * (1 - t) : -shift * (1 - t);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Opacity(
              opacity: 1 - t,
              child: Transform.translate(
                offset: Offset(0, previewY),
                child: widget.preview,
              ),
            ),
            if (t > 0)
              if (_shownActivity case final activity?)
                PositionedDirectional(
                  top: 0,
                  start: 0,
                  end: 0,
                  child: Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, activityY),
                      child: activity,
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
