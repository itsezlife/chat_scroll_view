import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

final _ramp = Waveform.fromPeaks([
  for (var index = 0; index < 100; index++) index % 32,
]);

MediaWaveformHeights _heights(
  MediaVoiceRowPolicy policy,
  Waveform? waveform,
  double width,
) => MediaWaveformHeights.of(waveform, bars: policy.bars, width: width);

void main() {
  const android = MediaVoiceRowPolicy.android;
  const ios = MediaVoiceRowPolicy.ios;
  const desktop = MediaVoiceRowPolicy.desktop;
  const web = MediaVoiceRowPolicy.web;

  group('V-42, P-50: the bars', () {
    test('android: 107 holds 35, each the first of its peaks', () {
      final values = _heights(android, _ramp, 107).values;
      expect(values, hasLength(35));
      expect(values[0], 2);
      // The peaks at 1 * 100 / 35 = 2 and at 11 * 100 / 35 = 31.
      expect(values[1], closeTo(2 + 14 * 2 / 31, 1e-9));
      expect(values[11], 16);
    });

    test('ios: a bar is the loudest of its peaks, less its round ends, or a '
        'dot', () {
      final values = _heights(
        ios,
        Waveform.fromPeaks(const [0, 31, 5, 2]),
        8,
      ).values;
      expect(values, [16, 2]);
    });

    test('desktop: whole heights against the loudest peak', () {
      final values = _heights(
        desktop,
        Waveform.fromPeaks(const [0, 10, 31]),
        400,
      ).values;
      // 3 + (10 * 14 + 16) ~/ 32 and 3 + (31 * 14 + 16) ~/ 32; one bar a peak.
      expect(values, [3, 7, 17]);
    });

    test('web: from the base, never under the least', () {
      final values = _heights(
        web,
        Waveform.fromPeaks(const [0, 31, 0]),
        400,
      ).values;
      expect(values, [4, closeTo((31 * 19 + 16) / 32, 1e-9), 4]);
    });

    test('a peak on a border counts for the bar it is more in', () {
      final values = _heights(
        desktop,
        Waveform.fromPeaks(const [1, 5, 2, 8]),
        6,
      ).values;
      // 5 and 8 of 8: 3 + (5 * 14 + 4) ~/ 9 and 3 + (8 * 14 + 4) ~/ 9.
      expect(values, [11, 15]);
    });

    test('no waveform draws flat', () {
      for (final policy in [android, ios, desktop, web]) {
        final values = _heights(policy, null, 120).values;
        expect(values, isNotEmpty);
        expect(values.toSet(), {policy.bars.minHeight});
      }
    });

    test('no room, no bars', () {
      expect(_heights(android, _ramp, 0).values, isEmpty);
    });
  });

  group('V-42: the played colour', () {
    MediaWaveformFrame at(
      MediaVoiceRowPolicy policy,
      double played, {
      bool unlistened = false,
    }) => MediaWaveformFrame.at(
      bars: policy.bars,
      width: 100,
      played: played,
      unlistened: unlistened,
    );

    for (final (played, unlistened, cut) in [
      (0.0, false, 0.0),
      (0.5, false, 51.0),
      (1.0, false, 102.0),
      (1.4, false, 102.0),
      (0.0, true, 102.0),
      (0.25, true, 25.5),
    ]) {
      test('android: $played${unlistened ? ', unlistened' : ''} ends at '
          '$cut', () {
        final frame = at(android, played, unlistened: unlistened);
        expect(frame.cut, closeTo(cut, 1e-9));
        expect(frame.blended, isNull);
      });
    }

    test('desktop ends where the share does', () {
      expect(at(desktop, 0.5).cut, 50);
    });

    test('ios blends the bar it is in', () {
      // 25 bars: 0.5 is 12 whole ones and half of the next.
      final frame = at(ios, 0.5);
      expect(frame.cut, 48);
      expect(frame.blended, 12);
      expect(frame.blend, closeTo(0.5, 1e-9));
      expect(at(ios, 1).blended, isNull);
    });
  });

  test('bars come in from the start, each in its turn', () {
    double at(int index, double appear) => MediaWaveformFrame.appearing(
      16,
      index: index,
      count: 10,
      appear: appear,
    );
    expect(at(0, 0), 0);
    expect(at(0, 0.05), 8);
    expect(at(0, 0.1), 16);
    expect(at(5, 0.5), 0);
    expect(at(5, 0.55), closeTo(8, 1e-9));
    expect(at(9, 1), 16);
  });

  test('the band starts off the left and slows down', () {
    const motion = MediaWaveformMotion();
    expect(motion.sweepAt(Duration.zero), -0.6);
    // One unit of time is one width.
    expect(
      motion.sweepAt(const Duration(milliseconds: 270)),
      closeTo(0.4, 1e-9),
    );
    // 1080 ms is 4 units: 4 ^ 0.75 = 2.828, less one turn of 1.6 and 0.6.
    expect(
      motion.sweepAt(const Duration(milliseconds: 1080)),
      closeTo(0.6284, 1e-3),
    );
  });
}
