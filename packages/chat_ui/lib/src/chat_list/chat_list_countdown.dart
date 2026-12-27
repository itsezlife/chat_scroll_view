import 'dart:async';

import 'package:content_model/content_model.dart' show MessagePreview;
import 'package:flutter/widgets.dart';

/// Builds [builder] with the present, and once more when [preview]'s time is
/// over ([MessagePreview.goesAt]): the line of what stays for some seconds
/// turns by itself, with its chat closed. Any other preview runs no timer.
class ChatListCountdown extends StatefulWidget {
  /// A row previewing [preview], told [now].
  const ChatListCountdown({
    required this.preview,
    required this.now,
    required this.builder,
    super.key,
  });

  /// What the row previews.
  final MessagePreview preview;

  /// The present.
  final DateTime Function() now;

  /// The row at a present.
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<ChatListCountdown> createState() => _ChatListCountdownState();
}

class _ChatListCountdownState extends State<ChatListCountdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void didUpdateWidget(ChatListCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preview.goesAt != widget.preview.goesAt) _arm();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm() {
    _timer?.cancel();
    _timer = null;
    if (widget.preview.spent) return;
    final left = widget.preview.goesAt?.difference(widget.now());
    if (left == null || left <= Duration.zero) return;
    _timer = Timer(left, _onTime);
  }

  void _onTime() {
    // The clock may have been set back meanwhile.
    _arm();
    if (_timer == null) setState(() {});
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.now());
}
