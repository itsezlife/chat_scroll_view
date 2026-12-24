import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';

/// The moving particles over one hidden picture outside the chat's messages: in
/// the send box, on the bar of an edit. Still with less motion.
class ChatSpoilerDust extends StatefulWidget {
  /// [look]'s particles, seeded by [seed].
  const ChatSpoilerDust({required this.look, required this.seed, super.key});

  /// What they look like.
  final MediaSpoilerLook look;

  /// Where they start: a picture keeps its own.
  final int seed;

  @override
  State<ChatSpoilerDust> createState() => _ChatSpoilerDustState();
}

class _ChatSpoilerDustState extends State<ChatSpoilerDust>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<Duration> _elapsed = ValueNotifier(Duration.zero);
  late final Ticker _ticker = createTicker((at) => _elapsed.value = at);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isStill = ChromeMotionScope.of(context).speed.isInstant;
    if (isStill) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start().ignore();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: MediaSpoilerParticles(
      look: widget.look,
      seed: widget.seed,
      elapsed: _elapsed,
    ),
  );
}
