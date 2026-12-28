import 'dart:typed_data';

import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// The loudness profile of a voice item, kept in its wire form as received.
///
/// ## Wire form
///
/// Peaks of [bitsPerPeak] bits (0 to [maxPeak]) packed without gaps, the low
/// bit first: peak `i` starts at bit `i × 5`, counted from the lowest bit of
/// the first byte. [standardLength] peaks take 63 bytes.
///
/// Any bytes are a waveform: other clients write other lengths, and a file
/// written badly still shows its row. [peaks] reads as many whole peaks as
/// the bytes hold and never throws; bits left over at the end are not a
/// peak. The bytes themselves are kept, so an item sent on carries what it
/// came with.
///
/// How many bars a row draws, and how peaks are gathered into them, is the
/// row's. Equal by [bytes].
@immutable
final class Waveform {
  /// The waveform of the packed [bytes], which are copied.
  Waveform(List<int> bytes)
    : bytes = Uint8List.fromList(bytes).asUnmodifiableView();

  /// The waveform of [peaks], packed; a peak outside 0 to [maxPeak] is
  /// clamped to it.
  factory Waveform.fromPeaks(List<int> peaks) {
    final bytes = Uint8List((peaks.length * bitsPerPeak + 7) ~/ 8);
    for (final (index, peak) in peaks.indexed) {
      final bit = index * bitsPerPeak;
      final shifted = peak.clamp(0, maxPeak) << (bit % 8);
      bytes[bit ~/ 8] |= shifted & 0xFF;
      if (shifted > 0xFF) bytes[bit ~/ 8 + 1] |= shifted >> 8;
    }
    return Waveform(bytes);
  }

  /// How many bits one peak takes.
  static const int bitsPerPeak = 5;

  /// The loudest a peak can be.
  static const int maxPeak = 31;

  /// How many peaks a recording is written with.
  static const int standardLength = 100;

  /// The packed peaks, as received. Unmodifiable.
  final Uint8List bytes;

  /// The peaks, each 0 to [maxPeak], in the order of the recording. Decoded
  /// once, at the first read; unmodifiable.
  late final Uint8List peaks = _decode(bytes);

  static Uint8List _decode(Uint8List bytes) {
    final peaks = Uint8List(bytes.length * 8 ~/ bitsPerPeak);
    for (var index = 0; index < peaks.length; index++) {
      final bit = index * bitsPerPeak;
      final byte = bit ~/ 8;
      final next = byte + 1 < bytes.length ? bytes[byte + 1] : 0;
      peaks[index] = ((bytes[byte] | next << 8) >> (bit % 8)) & maxPeak;
    }
    return peaks.asUnmodifiableView();
  }

  @override
  bool operator ==(Object other) =>
      other is Waveform && ValueEquality.lists(other.bytes, bytes);

  @override
  int get hashCode => Object.hashAll(bytes);

  @override
  String toString() => 'Waveform(${bytes.length} bytes)';
}
