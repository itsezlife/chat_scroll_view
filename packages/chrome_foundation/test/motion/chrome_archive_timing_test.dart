import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the way back from past the row shortens with the overscroll', () {
    expect(
      ChromeArchiveTiming.bandBack(0, 72),
      const Duration(milliseconds: 350),
    );
    expect(
      ChromeArchiveTiming.bandBack(36, 72),
      const Duration(milliseconds: 290),
    );
    expect(
      ChromeArchiveTiming.bandBack(72, 72),
      const Duration(milliseconds: 230),
    );
    // Never past the band; no band, the full time.
    expect(
      ChromeArchiveTiming.bandBack(500, 72),
      const Duration(milliseconds: 230),
    );
    expect(
      ChromeArchiveTiming.bandBack(10, 0),
      const Duration(milliseconds: 350),
    );
  });

  test('the pull arms and settles in its own times', () {
    expect(ChromeArchiveTiming.pullArm.duration.inMilliseconds, 230);
    expect(ChromeArchiveTiming.pullArrow.duration.inMilliseconds, 250);
    expect(ChromeArchiveTiming.pullWords.duration.inMilliseconds, 170);
    expect(ChromeArchiveTiming.settle.duration.inMilliseconds, 250);
    expect(ChromeArchiveTiming.avatar.duration.inMilliseconds, 230);
  });
}
