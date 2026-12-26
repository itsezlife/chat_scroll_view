import 'dart:typed_data';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  test('reads five-bit peaks, the low bit first', () {
    // 1, 2, 3 and 31, packed by hand: 00001, 00010, 00011, 11111 laid from
    // the lowest bit up give 0x41, 0x8C, 0x0F.
    expect(Waveform(const [0x41, 0x8C, 0x0F]).peaks, [1, 2, 3, 31]);
  });

  test('packs peaks into the same bytes, clamping what does not fit', () {
    expect(Waveform.fromPeaks(const [1, 2, 3, 31]).bytes, [0x41, 0x8C, 0x0F]);
    expect(Waveform.fromPeaks(const [-4, 99]).peaks.take(2), [0, 31]);
  });

  test('a recording is 100 peaks in 63 bytes, kept as received', () {
    final received = Uint8List.fromList([
      for (var i = 0; i < 63; i++) (i * 37 + 11) & 0xFF,
    ]);
    final waveform = Waveform(received);

    expect(waveform.bytes, received);
    expect(waveform.peaks, hasLength(Waveform.standardLength));
    expect(Waveform.fromPeaks(List.filled(100, 7)).bytes, hasLength(63));
  });

  test('any length reads, bits left over dropped', () {
    for (final (length, peaks) in [
      (0, 0),
      (1, 1),
      (2, 3),
      (5, 8),
      (200, 320),
    ]) {
      final waveform = Waveform(List.filled(length, 0xFF));
      expect(waveform.peaks, List.filled(peaks, Waveform.maxPeak));
    }
  });

  test('is a value over a copy of its bytes', () {
    final bytes = [1, 2, 3];
    final waveform = Waveform(bytes);
    bytes[0] = 9;

    expect(waveform, Waveform(const [1, 2, 3]));
    expect(waveform.hashCode, Waveform(const [1, 2, 3]).hashCode);
    expect(waveform, isNot(Waveform(bytes)));
    expect(() => waveform.bytes[0] = 5, throwsUnsupportedError);
    expect(() => waveform.peaks[0] = 5, throwsUnsupportedError);
  });
}
