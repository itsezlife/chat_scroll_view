/// What was picked, as a picture of the asset pipeline.
library;

import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_library/mpx_library.dart';

IntakeFile _file(
  String name, {
  String? mimeType,
  IntakeSource? source,
  int size = 9,
}) => IntakeFile(
  source: source ?? IntakeSource.path('/p/$name'),
  name: name,
  size: size,
  mimeType: mimeType,
);

FetchRequest _content(MediaDescriptor descriptor) => FetchRequest(
  descriptor: descriptor,
  part: FetchPart.content,
  priority: AssetPriority.visible,
  cancellation: CancellationToken(),
);

void main() {
  late IntakeItems items;
  late ContentFetcher route;
  final read = <Object>[];

  setUp(() {
    read.clear();
    items = IntakeItems();
    route = items.route(
      FakeFetcher(),
      readBlob: (handle) async {
        read.add(handle);
        return Uint8List.fromList([7]);
      },
    );
  });

  MediaDescriptor? pictureOf(IntakeFile file, {bool asMedia = true}) =>
      items.pictureOf(items.itemOf(file, asMedia: asMedia));

  const blob = IntakeSource.blob(1);
  final table = <(IntakeFile, MediaKind?)>[
    (_file('a.jpg'), MediaKind.still),
    (_file('a', mimeType: 'image/png'), MediaKind.still),
    (_file('a.gif'), MediaKind.animatedImage),
    (_file('a.mp4'), MediaKind.video),
    (_file('a.mp3'), null),
    (_file('a.pdf'), null),
    (_file('a.jpg', source: blob), MediaKind.still),
    (_file('a.mp4', source: blob), null),
  ];
  for (final (file, kind) in table) {
    for (final asMedia in [true, false]) {
      test('${file.name} (${file.mimeType}) from '
          '${file.source.runtimeType}, as media: $asMedia, is a '
          '${kind?.name ?? 'file without a picture'}', () {
        expect(pictureOf(file, asMedia: asMedia)?.kind, kind);
      });
    }
  }

  test('its picture is read where it was picked, and is no download', () async {
    final picture = pictureOf(_file('a.jpg'))!;
    final fetched = await route.fetch(_content(picture));
    expect((fetched as FetchedFile).path, '/p/a.jpg');
    expect(route.needsDownload(picture.key), isFalse);
  });

  test("a browser's is read by the host", () async {
    final picture = pictureOf(_file('a.jpg', source: blob))!;
    final fetched = await route.fetch(_content(picture));
    expect((fetched as FetchedBytes).bytes, [7]);
    expect(read, [1]);
  });

  test(
    'its key stays, says nothing of the path, and changes with the file',
    () {
      final key = pictureOf(_file('a.jpg'))!.key;
      expect(pictureOf(_file('a.jpg'))!.key, key);
      expect(key.encoded, isNot(contains('a.jpg')));
      expect(pictureOf(_file('a.jpg', size: 10))!.key, isNot(key));
    },
  );

  test('without a pipeline there is none', () {
    final items = IntakeItems();
    expect(
      items.pictureOf(items.itemOf(_file('a.jpg'), asMedia: true)),
      isNull,
    );
  });

  test('a file of a kept draft has one too, without its intake file', () {
    const item = AttachItem(
      id: AttachItemId('file:/p/a.jpg'),
      source: AttachSource.file('/p/a.jpg'),
      kind: AttachKind.photo,
      facts: AttachFacts(name: 'a.jpg'),
    );
    expect(items.pictureOf(item)?.kind, MediaKind.still);
  });
}
