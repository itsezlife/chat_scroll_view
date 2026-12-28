import 'dart:typed_data';

/// How long a small audio file sounds, read from its bytes: no player is
/// opened to tell whether a file may be a tone.
///
/// | The file | Its length |
/// | --- | --- |
/// | MP3 | the samples of its frames, one by one, so that a variable rate counts right |
/// | Ogg with Opus or Vorbis | the position of its last page |
/// | M4A | its movie header |
abstract final class ToneLength {
  /// The length of the file [bytes]; null for one of another type and for one
  /// that does not say.
  static Duration? of(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    return switch (bytes) {
      _ when _says(bytes, 0, 'OggS') => _ogg(bytes, data),
      _ when _says(bytes, 4, 'ftyp') => _mp4(bytes, data, 0, bytes.length),
      _ => _mp3(bytes, data),
    };
  }

  static bool _says(Uint8List bytes, int at, String mark) {
    if (at + mark.length > bytes.length) return false;
    for (var i = 0; i < mark.length; i++) {
      if (bytes[at + i] != mark.codeUnitAt(i)) return false;
    }
    return true;
  }

  static Duration? _samples(int samples, int rate) => samples <= 0 || rate <= 0
      ? null
      : Duration(
          microseconds: samples * Duration.microsecondsPerSecond ~/ rate,
        );

  // --- Ogg ----------------------------------------------------------------------

  static const int _pageHead = 27;

  static Duration? _ogg(Uint8List bytes, ByteData data) {
    if (bytes.length <= _pageHead) return null;
    final body = _pageHead + bytes[26];
    final (skip, rate) = switch (bytes) {
      _ when _says(bytes, body, 'OpusHead') && body + 12 <= bytes.length => (
        data.getUint16(body + 10, Endian.little),
        // Its positions count at this rate, whatever it was made from.
        48000,
      ),
      _ when _says(bytes, body + 1, 'vorbis') && body + 16 <= bytes.length => (
        0,
        data.getUint32(body + 12, Endian.little),
      ),
      _ => (0, 0),
    };
    for (var at = bytes.length - _pageHead; at > 0; at--) {
      if (!_says(bytes, at, 'OggS')) continue;
      // Below 2^53, which is all a page of a browser's integers holds.
      final position =
          data.getUint32(at + 10, Endian.little) * 0x100000000 +
          data.getUint32(at + 6, Endian.little);
      return _samples(position - skip, rate);
    }
    return null;
  }

  // --- MP4 ----------------------------------------------------------------------

  static Duration? _mp4(Uint8List bytes, ByteData data, int from, int to) {
    for (var at = from; at + 8 <= to;) {
      final size = data.getUint32(at);
      if (size < 8 || at + size > to) return null;
      final body = at + 8;
      if (_says(bytes, at + 4, 'moov')) {
        return _mp4(bytes, data, body, at + size);
      }
      if (_says(bytes, at + 4, 'mvhd')) {
        // The second version has eight bytes to each time.
        final long = bytes[body] == 1;
        final scale = body + (long ? 20 : 12);
        if (scale + (long ? 12 : 8) > at + size) return null;
        return _samples(
          data.getUint32(scale + (long ? 8 : 4)),
          data.getUint32(scale),
        );
      }
      at += size;
    }
    return null;
  }

  // --- MP3 ----------------------------------------------------------------------

  static const List<int> _rates = [44100, 48000, 32000];
  static const List<int> _kbits1 = [
    0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, //
  ];
  static const List<int> _kbits2 = [
    0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, //
  ];

  static Duration? _mp3(Uint8List bytes, ByteData data) {
    var at = 0;
    if (_says(bytes, 0, 'ID3') && bytes.length >= 10) {
      final size = bytes[6] << 21 | bytes[7] << 14 | bytes[8] << 7 | bytes[9];
      at = 10 + size;
    }
    var samples = 0;
    var rate = 0;
    while (at + 4 <= bytes.length) {
      final frame = _frame(data.getUint32(at));
      if (frame == null) {
        // Padding before the first frame; after the last one, another tag.
        if (samples > 0) break;
        at++;
        continue;
      }
      samples += frame.samples;
      rate = frame.rate;
      at += frame.bytes;
    }
    return _samples(samples, rate);
  }

  // The frame of the header [head], of layer III, or null for no header.
  static ({int bytes, int samples, int rate})? _frame(int head) {
    if (head >> 21 & 0x7ff != 0x7ff || head >> 17 & 3 != 1) return null;
    final version = head >> 19 & 3;
    final kbits = head >> 12 & 15;
    final rateOf = head >> 10 & 3;
    if (version == 1 || kbits == 0 || kbits == 15 || rateOf == 3) return null;
    final first = version == 3;
    final rate = _rates[rateOf] ~/ (first ? 1 : (version == 2 ? 2 : 4));
    final samples = first ? 1152 : 576;
    final bitrate = (first ? _kbits1 : _kbits2)[kbits] * 1000;
    return (
      bytes: samples ~/ 8 * bitrate ~/ rate + (head >> 9 & 1),
      samples: samples,
      rate: rate,
    );
  }
}
