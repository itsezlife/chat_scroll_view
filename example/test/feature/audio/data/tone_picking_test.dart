import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/feature/audio/data/tone_picking.dart';
import 'package:content_model/content_model.dart' show ToneCandidate;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

void main() {
  late FakeFileIntake intake;
  late List<String> read;
  late TonePicking picking;

  // Forty frames of 128 kbit/s at 44.1 kHz.
  final mp3 = Uint8List(40 * 417);
  for (var at = 0; at < mp3.length; at += 417) {
    mp3.setAll(at, [0xFF, 0xFB, 0x90, 0]);
  }

  setUp(() {
    intake = FakeFileIntake();
    read = [];
    picking = TonePicking(
      intake: () async => intake,
      maxBytes: 100 * 1024,
      read: (path) async {
        read.add(path);
        return mp3;
      },
    );
  });

  test('a picked file is a candidate with its length; one file is asked for, '
      'and none picked is none', () async {
    intake.enqueuePick([
      IntakeFile(
        source: const IntakeSource.path('/music/bell.mp3'),
        name: 'bell.mp3',
        size: mp3.length,
        mimeType: 'audio/mpeg',
      ),
    ]);

    final candidate = await picking.pick();
    expect(
      candidate,
      isA<ToneCandidate>()
          .having((c) => c.file, 'file', Uri.file('/music/bell.mp3'))
          .having((c) => c.name, 'name', 'bell.mp3')
          .having((c) => c.bytes, 'bytes', mp3.length)
          .having((c) => c.mimeType, 'mimeType', 'audio/mpeg')
          .having((c) => c.length?.inMilliseconds, 'length', closeTo(1045, 5)),
    );
    expect(intake.pickRequests.single.multiple, isFalse);

    expect(await picking.pick(), isNull);
  });

  test('a file too large to be a tone is not read', () async {
    intake.enqueuePick([
      const IntakeFile(
        source: IntakeSource.path('/music/film.mp3'),
        name: 'film.mp3',
        size: 900 * 1024 * 1024,
      ),
    ]);

    final candidate = await picking.pick();
    expect(candidate?.bytes, 900 * 1024 * 1024);
    expect(candidate?.length, isNull);
    expect(read, isEmpty);
  });
}
