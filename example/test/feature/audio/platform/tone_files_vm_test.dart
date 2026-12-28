import 'dart:io';
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/feature/audio/platform/tone_files_vm.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory base;
  late ToneFiles$Folder files;

  setUp(() {
    base = Directory.systemTemp.createTempSync('tones');
    addTearDown(() => base.deleteSync(recursive: true));
    files = ToneFiles$Folder(
      () async => Directory.fromUri(base.uri.resolve('tones/')),
    );
  });

  test('a picked file is copied: it may go, the tone stays', () async {
    final picked = File.fromUri(base.uri.resolve('picked note.mp3'))
      ..writeAsBytesSync([1, 2, 3]);

    await files.keep(picked.uri, 'a.mp3');
    picked.deleteSync();

    final found = await files.find('a.mp3');
    expect(File.fromUri(found!).readAsBytesSync(), [1, 2, 3]);
  });

  test("a message's audio is written from its bytes", () async {
    await files.keep(
      Uri.dataFromBytes(Uint8List.fromList([4, 5]), mimeType: 'audio/ogg'),
      'b.ogg',
    );

    expect(File.fromUri((await files.find('b.ogg'))!).readAsBytesSync(), [
      4,
      5,
    ]);
  });

  test('a dropped file is gone, and dropping it again is nothing', () async {
    await files.keep(Uri.dataFromBytes(const [1]), 'c.mp3');
    await files.drop('c.mp3');
    await files.drop('c.mp3');

    expect(await files.find('c.mp3'), isNull);
    expect(base.listSync(recursive: true).whereType<File>(), isEmpty);
  });

  test('a file that cannot be read keeps nothing', () async {
    await expectLater(
      files.keep(base.uri.resolve('none.mp3'), 'd.mp3'),
      throwsA(isA<IOException>()),
    );
    expect(await files.find('d.mp3'), isNull);
  });
}
