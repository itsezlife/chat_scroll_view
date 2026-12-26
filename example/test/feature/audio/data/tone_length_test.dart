import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/feature/audio/data/tone_length.dart';
import 'package:flutter_test/flutter_test.dart';

/// [count] frames of MPEG-1 layer III, 128 kbit/s at 44.1 kHz: 417 bytes and
/// 1152 samples each.
Uint8List _mp3(int count, {int tag = 0}) {
  final out = BytesBuilder();
  if (tag > 0) {
    out
      ..add([...'ID3'.codeUnits, 4, 0, 0, 0, 0, tag >> 7, tag & 0x7f])
      ..add(Uint8List(tag)..fillRange(0, tag, 0xff));
  }
  for (var i = 0; i < count; i++) {
    out.add(Uint8List(417)..setAll(0, [0xff, 0xfb, 0x90, 0x00]));
  }
  return out.toBytes();
}

/// One Ogg page holding [body], [granule] samples in.
Uint8List _page(int granule, List<int> body) {
  final head = ByteData(28)
    ..setUint8(5, 0)
    ..setUint32(6, granule, Endian.little)
    ..setUint8(26, 1)
    ..setUint8(27, body.length);
  final bytes = head.buffer.asUint8List()..setAll(0, 'OggS'.codeUnits);
  return Uint8List.fromList([...bytes, ...body]);
}

Uint8List _box(String type, List<int> body) => Uint8List.fromList([
  ...(ByteData(4)..setUint32(0, body.length + 8)).buffer.asUint8List(),
  ...type.codeUnits,
  ...body,
]);

void main() {
  test('an MP3 is as long as its frames, whatever tag stands before them', () {
    // 100 frames of 1152 samples at 44.1 kHz.
    const length = Duration(microseconds: 2612244);
    expect(ToneLength.of(_mp3(100)), length);
    expect(ToneLength.of(_mp3(100, tag: 300)), length);
  });

  test('an Opus file is as long as its last page says, less its pre-skip', () {
    final head = [
      ...'OpusHead'.codeUnits,
      1,
      1,
      0x38,
      0x01,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ];
    final bytes = [
      ..._page(0, head),
      ..._page(48000 + 312, [1, 2, 3]),
    ];

    expect(
      ToneLength.of(Uint8List.fromList(bytes)),
      const Duration(seconds: 1),
    );
  });

  test('a Vorbis file is as long as its last page says, at its rate', () {
    final head = Uint8List(30)
      ..setAll(0, [1, ...'vorbis'.codeUnits, 0, 0, 0, 0, 2])
      ..setAll(12, [0x44, 0xac, 0, 0]);
    final bytes = [
      ..._page(0, head),
      ..._page(66150, [1]),
    ];

    expect(
      ToneLength.of(Uint8List.fromList(bytes)),
      const Duration(milliseconds: 1500),
    );
  });

  test('an M4A is as long as its movie header says, wherever it stands', () {
    final header = ByteData(100)
      ..setUint32(12, 1000)
      ..setUint32(16, 3250);
    final movie = _box('moov', _box('mvhd', header.buffer.asUint8List()));

    expect(
      ToneLength.of(
        Uint8List.fromList([
          ..._box('ftyp', 'M4A '.codeUnits),
          ..._box('mdat', Uint8List(64)),
          ...movie,
        ]),
      ),
      const Duration(milliseconds: 3250),
    );
  });

  test('of a file that is none of these, or is cut, there is no length', () {
    expect(ToneLength.of(Uint8List(0)), isNull);
    expect(ToneLength.of(Uint8List.fromList('RIFF....WAVE'.codeUnits)), isNull);
    expect(ToneLength.of(Uint8List.fromList('OggS'.codeUnits)), isNull);
    expect(ToneLength.of(_box('ftyp', 'M4A '.codeUnits)), isNull);
    expect(
      ToneLength.of(Uint8List.fromList([0, 0, 0, 0, ...'ftyp'.codeUnits])),
      isNull,
    );
  });
}
