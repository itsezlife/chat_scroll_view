/// The files the user's items went out as, let go once no message shows the
/// item: what the preparation wrote goes, the user's own file never does.
///
/// **Seam:** [DemoSentFiles] over a fake store, real files in a temporary
/// folder and publish jobs as the engine reports them.
library;

import 'dart:async';
import 'dart:io';

import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_sent_files.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

void main() {
  final prepared = DemoOutgoingMedia().mint();
  final own = DemoOutgoingMedia().mint();
  late Directory root;
  late File output;
  late File thumbnail;
  late File original;

  setUp(() {
    root = Directory.systemTemp.createTempSync('sent_files_');
    addTearDown(() => root.deleteSync(recursive: true));
    File file(String path) => File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync('bytes');
    output = file('work/out.jpg');
    thumbnail = file('work/out.thumb.jpg');
    original = file('library/own.jpg');
  });

  PublishItemSnapshot sent(
    MediaKey key,
    File file, {
    required bool isOriginal,
    String? thumbnailPath,
  }) => PublishItemSnapshot(
    itemId: key.encoded,
    key: key,
    state: const PublishItemState.waiting(),
    sent: PreparedMedia(
      kind: PreparedKind.photo,
      path: file.path,
      isOriginal: isOriginal,
      byteSize: 5,
      thumbnailPath: thumbnailPath,
    ),
  );

  for (final isRestarted in [false, true]) {
    test('letting go deletes the written files alone'
        '${isRestarted ? ', after a restart too' : ''}', () async {
      final store = FakeKeyValueStore();
      DemoSentFiles over() =>
          DemoSentFiles(store, workDirectory: () async => '${root.path}/work');
      var files = over();
      final subscription = files.follow(
        Stream.value([
          PublishJobSnapshot(
            id: const PublishJobId.parse('job-1'),
            tag: 'c1',
            publisher: 'chat.edit',
            createdAt: DateTime.utc(2026),
            state: const PublishJobState.uploading(),
            items: [
              sent(
                prepared,
                output,
                isOriginal: false,
                thumbnailPath: thumbnail.path,
              ),
              sent(own, original, isOriginal: true),
            ],
          ),
        ]),
      );
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      if (isRestarted) files = over();

      await files.letGo({prepared, own});

      expect(output.existsSync(), isFalse);
      expect(thumbnail.existsSync(), isFalse);
      expect(original.existsSync(), isTrue);
      expect(await files.localContentOf(prepared), isNull);
    });
  }
}
