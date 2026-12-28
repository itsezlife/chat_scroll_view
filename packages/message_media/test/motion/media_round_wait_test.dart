/// When a playing round's wait for bytes shows, and how it comes and goes.
///
/// **Seam:** `MediaRoundWait.advance`, a value, over each platform's
/// `MediaRowBuffering`.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

void main() {
  MediaRoundWait run(
    MediaRoundWait from,
    int ms, {
    required MediaRowBuffering buffering,
    bool isWaiting = true,
    bool isActive = true,
  }) {
    var wait = from;
    for (var at = 0; at < ms; at += 10) {
      wait = wait.advance(
        const Duration(milliseconds: 10),
        buffering: buffering,
        isActive: isActive,
        isWaiting: isWaiting,
      );
    }
    return wait;
  }

  for (final (name, policy, first, later) in [
    ('android', MediaRoundRowPolicy.android, 1000, 0),
    ('ios', MediaRoundRowPolicy.ios, 750, 750),
    ('desktop', MediaRoundRowPolicy.desktop, 500, 500),
    ('web', MediaRoundRowPolicy.web, 0, 0),
  ]) {
    test('V-42, P-59: $name shows the first after $first ms, a later one '
        'after $later', () {
      final buffering = policy.buffering;
      final fade = buffering.fadeIn.inMilliseconds;
      var wait = MediaRoundWait.none;
      if (first > 0) {
        wait = run(wait, first - 10, buffering: buffering);
        expect(wait.opacity, 0);
      }
      wait = run(wait, 10 + fade, buffering: buffering);
      expect(wait.opacity, 1);
      wait = run(
        wait,
        buffering.fadeOut.inMilliseconds + 10,
        buffering: buffering,
        isWaiting: false,
      );
      expect(wait.opacity, 0);
      expect(wait.isSettled(isWaiting: false), isTrue);
      if (later > 0) {
        wait = run(wait, later - 10, buffering: buffering);
        expect(wait.opacity, 0);
      }
      expect(run(wait, 10 + fade, buffering: buffering).opacity, 1);
    });
  }

  test('an item that left starts anew', () {
    const buffering = MediaRowBuffering(
      first: Duration(seconds: 1),
      later: Duration.zero,
    );
    var wait = run(MediaRoundWait.none, 1000, buffering: buffering);
    expect(wait.opacity, 1);
    wait = run(wait, 10, buffering: buffering, isActive: false);
    expect(wait, MediaRoundWait.none);
  });
}
