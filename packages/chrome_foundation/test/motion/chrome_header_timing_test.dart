import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the bar cells and the shadow come and go over 350 ms', () {
    expect(ChromeHeaderTiming.control.duration.inMilliseconds, 350);
    expect(ChromeHeaderTiming.control.curve, Curves.easeOutQuint);
    expect(ChromeHeaderTiming.hiddenScale, 0.4);
    expect(ChromeHeaderTiming.shadow.duration.inMilliseconds, 350);
  });

  test('the selection takes the bar over in 200 ms, Done fades in 180', () {
    expect(ChromeHeaderTiming.selection.duration.inMilliseconds, 200);
    expect(ChromeHeaderTiming.selection.curve, Curves.ease);
    expect(ChromeHeaderTiming.selectionCells.duration.inMilliseconds, 200);
    expect(ChromeHeaderTiming.selectionCellScale, 0.1);
    expect(ChromeHeaderTiming.done.duration.inMilliseconds, 180);
  });
}
