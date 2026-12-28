/// The sent circle on its way into its row, by the numbers.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // A circle of 41 at the end of the composer, a control of 48 in a row.
  final from = Rect.fromCircle(center: const Offset(355, 700), radius: 41);
  final to = Rect.fromCircle(center: const Offset(155, 600), radius: 24);
  RecordFlightFrame at(int ms, {RecordFlightSpec? spec}) =>
      RecordFlightFrame.at(
        Duration(milliseconds: ms),
        spec ?? RecordFlightSpec.android,
        from: from,
        to: to,
      );

  // The share of each way at a time, worked out from the two curves by hand
  // (a solver of the cubics, not this package).
  for (final (ms, x, y, waves, glyph) in [
    (0, 0.0, 0.0, 1.0, 1.0),
    (55, 0.7754, 0.4085, 0.5833, 0.75),
    (110, 0.966, 0.8024, 0.1667, 0.5),
    (165, 0.9974, 0.9605, 0.0, 0.25),
    (220, 1.0, 1.0, 0.0, 0.0),
  ]) {
    test('after $ms ms', () {
      final frame = at(ms);
      expect(frame.centre.dx, closeTo(355 - 200 * x, 0.4));
      expect(frame.centre.dy, closeTo(700 - 100 * y, 0.4));
      expect(frame.radius, closeTo(41 - 17 * y, 0.1));
      expect(frame.arrived, closeTo(y, 0.003));
      expect(frame.waves, closeTo(waves, 0.001));
      expect(frame.glyph, closeTo(glyph, 0.001));
      expect(frame.isOver, ms == 220);
    });
  }

  test('it is a circle all the way, whatever the two curves do', () {
    for (var ms = 0; ms <= 300; ms += 20) {
      for (final spec in [RecordFlightSpec.android, RecordFlightSpec.ios]) {
        final frame = at(ms, spec: spec);
        expect(frame.rect.width, closeTo(frame.rect.height, 1e-9));
      }
    }
  });

  test('each platform has its own, a desktop and the web have none', () {
    expect(ChatRecordStyle.android.flight, RecordFlightSpec.android);
    expect(ChatRecordStyle.ios.flight, RecordFlightSpec.ios);
    expect(ChatRecordStyle.desktop.flight, isNull);
    expect(ChatRecordStyle.web.flight, isNull);
    expect(
      ChatRecordStyle.android.copyWith(withoutFlight: true).flight,
      isNull,
    );
  });
}
