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

  Future<Uint8List?> read(List<LocalContentSource> local) => MessageSoundBytes(
    local: local,
    server: (_) async => bytes(3),
    readFile: (path) async => bytes(path == '/own.ogg' ? 1 : 0),
  ).of(key);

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
}
