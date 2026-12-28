import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('P-19: a press goes to the next step, from the last to the first', () {
    const tap = PlayerBarSpeedTap$Cycle([1, 1.5, 2], countsUp: true);
    double? next(double speed) => tap.next(speed, other: 1.7);
    expect([1.0, 1.5, 2.0].map(next), [1.5, 2, 1]);
    // One in between counts as the step above.
    expect([0.5, 1.2, 1.7, 3.0].map(next), [1.5, 2, 1, 1]);
    expect([1.1, 1.6].map(next), [1.5, 2], reason: 'just past a step');
  });

  test('P-19: or one in between counts as the step below', () {
    const tap = PlayerBarSpeedTap$Cycle([0.5, 1, 1.5, 2]);
    double? next(double speed) => tap.next(speed, other: 1.7);
    expect([0.5, 1.0, 1.5, 2.0].map(next), [1, 1.5, 2, 1]);
    expect([0.3, 0.7, 1.2, 1.7, 2.5].map(next), [0.5, 1, 1.5, 2, 1]);
  });

  test('P-19: a press switches between 1 and the last other speed', () {
    const tap = PlayerBarSpeedTap$Switch();
    expect(tap.next(1, other: 1.2), 1.2);
    expect(tap.next(1.2, other: 1.2), 1);
    expect(tap.next(1.04, other: 1.7), 1.7, reason: 'reads as 1');
  });

  test('P-19: a press opens the menu', () {
    expect(const PlayerBarSpeedTap$Menu().next(1.5, other: 1.7), isNull);
  });

  test('P-18: the knob stays in its range and sticks', () {
    const slider = PlayerBarSpeedSlider(0.5, 2.5, sticksTo: [1, 1.5]);
    expect(slider.knobAt(0.1), 0.5);
    expect(slider.knobAt(9), 2.5);
    expect(slider.knobAt(1.04), 1);
    expect(slider.knobAt(1.46), 1.5);
    expect(slider.knobAt(1.23), 1.23);
  });
}
