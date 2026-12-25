/// The pictures of image files on the device.
///
/// **Seam:** [LocalFilePictures] over the outgoing media's own registry.
library;

import 'package:chat_scroll_view_example/src/feature/composer/data/local_file_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/demo_outgoing_media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';

IntakeFile _file(String name, {int size = 10, String? mimeType}) => IntakeFile(
  source: IntakeSource.path('/pictures/$name'),
  name: name,
  size: size,
  mimeType: mimeType,
);

final class _NothingElse implements ContentFetcher {
  @override
  Future<FetchedContent> fetch(FetchRequest request) =>
      throw StateError('not a file of the device');

  @override
  bool needsDownload(MediaKey key) => true;
}

void main() {
  late List<MediaDescriptor> known;
  late DemoOutgoingMedia media;
  late LocalFilePictures pictures;

  setUp(() {
    known = [];
    media = DemoOutgoingMedia(know: known.add);
    pictures = LocalFilePictures(media);
  });

  test('an image file is known once, and read where it is', () async {
    final route = media.route(_NothingElse());
    final key = pictures.of(_file('a.jpg'));
    expect(key, isNotNull);
    expect(pictures.of(_file('a.jpg')), key);
    expect(known.single.key, key);
    expect(route.needsDownload(known.single.key), isFalse);
    final content = await route.fetch(
      FetchRequest(
        descriptor: known.single,
        part: FetchPart.content,
        priority: AssetPriority.visible,
        cancellation: CancellationToken(),
      ),
    );
    expect(content, isA<FetchedFile>());
    expect((content as FetchedFile).path, '/pictures/a.jpg');
  });

  test('a file written over at its place is another picture', () {
    expect(
      pictures.of(_file('a.jpg', size: 11)),
      isNot(pictures.of(_file('a.jpg'))),
    );
  });

  test('only a still picture at a path has one', () {
    expect(pictures.of(_file('photo', mimeType: 'image/png')), isNotNull);
    for (final name in ['a.pdf', 'a.mp4', 'a.psd', 'a']) {
      expect(pictures.of(_file(name)), isNull, reason: name);
    }
    expect(
      pictures.of(
        const IntakeFile(
          source: IntakeSource.blob(Object()),
          name: 'a.jpg',
          size: 10,
        ),
      ),
      isNull,
    );
  });
}
