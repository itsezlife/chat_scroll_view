import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/feature/audio/data/message_sound_bytes.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_content_source.dart';
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

final class _Holds implements LocalContentSource {
  _Holds(this.content);

  final FetchedContent? content;

  @override
  Future<FetchedContent?> localContentOf(MediaKey key) async => content;
}

void main() {
  const key = ContentKey.document('voice');
  Uint8List bytes(int value) => Uint8List.fromList([value]);

  MessageSoundBytes over(List<LocalContentSource> local, {Uint8List? server}) =>
      MessageSoundBytes(
        local: local,
        server: (_) async => server,
        readFile: (path) async => bytes(path == '/own.ogg' ? 1 : 0),
      );

  Future<Uint8List?> read(List<LocalContentSource> local) =>
      over(local, server: bytes(3)).of(key);

  test('are the first held on the device, in a file or in memory, else the '
      "server's", () async {
    var isReleased = false;
    expect(
      await read([
        _Holds(null),
        _Holds(
          FetchedContent.file('/own.ogg', onRelease: () => isReleased = true),
        ),
        _Holds(FetchedContent.bytes(bytes(2))),
      ]),
      [1],
    );
    expect(isReleased, isTrue);
    expect(await read([_Holds(FetchedContent.bytes(bytes(2)))]), [2]);
    expect(await read([_Holds(null)]), [3]);
  });

  test('a file is lent by its path, and held until it is given back', () async {
    var isReleased = false;
    final file = await over([
      _Holds(
        FetchedContent.file('/own.ogg', onRelease: () => isReleased = true),
      ),
    ]).lend(key);
    expect(file.path, '/own.ogg');
    expect(await file.read(), [1]);
    expect(isReleased, isFalse);
    await file.release();
    expect(isReleased, isTrue);
  });

  test("one of the server's is lent by its bytes, and one that is nowhere is "
      'an error', () async {
    final file = await over(const [], server: bytes(3)).lend(key);
    expect(file.path, isNull);
    expect(await file.read(), [3]);
    await expectLater(over(const []).lend(key), throwsStateError);
  });
}
