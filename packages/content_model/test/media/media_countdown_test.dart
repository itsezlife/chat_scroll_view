import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  final opened = DateTime.utc(2026, 1, 1, 12);
  final ten = MediaCountdown.of(
    const MediaLifetime.seconds(10),
    openedAt: opened,
  );

  test('only an item of seconds, opened at a known time, counts down', () {
    expect(
      ten,
      MediaCountdown(
        endsAt: opened.add(const Duration(seconds: 10)),
        total: const Duration(seconds: 10),
      ),
    );
    expect(MediaCountdown.of(const MediaLifetime.seconds(10)), isNull);
    expect(MediaCountdown.of(MediaLifetime.once, openedAt: opened), isNull);
    expect(MediaCountdown.of(MediaLifetime.none, openedAt: opened), isNull);
  });

  for (final (ms, share, seconds, isOver) in const [
    // A device whose clock is behind the server's.
    (-2000, 1.0, 10, false),
    (0, 1.0, 10, false),
    (1, 0.9999, 10, false),
    (2500, 0.75, 8, false),
    (5000, 0.5, 5, false),
    (9999, 0.0001, 1, false),
    (10000, 0.0, 0, true),
    (90000, 0.0, 0, true),
  ]) {
    test('$ms ms after it was opened', () {
      final now = opened.add(Duration(milliseconds: ms));
      final countdown = MediaCountdown(
        endsAt: opened.add(const Duration(seconds: 10)),
        total: const Duration(seconds: 10),
      );
      expect(countdown.shareAt(now), closeTo(share, 1e-9));
      expect(countdown.leftAt(now).inMilliseconds, (share * 10000).round());
      expect(countdown.secondsAt(now), seconds);
      expect(countdown.isOverAt(now), isOver);
    });
  }
}
