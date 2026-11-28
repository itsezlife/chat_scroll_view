import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/testing.dart';

void main() {
  late Directory output;
  late FakeMediaLibrary library;

  setUp(() {
    output = Directory.systemTemp.createTempSync('attach_preparation_');
    library = FakeMediaLibrary(assets: 2);
  });

  tearDown(() async {
    await library.dispose();
    output.deleteSync(recursive: true);
  });

  AttachItemId idAt(int index) =>
      AttachItemId(FakeMediaLibrary.assetAt(index).id.value);

  // A photo is encoded into the output folder; a video goes as it is.
  Future<PreparedMedia> prepare(
    PreparationInput input,
    PreparationIntent intent,
  ) async => switch (intent) {
    PreparationIntent$Photo() => PreparedMedia(
      kind: PreparedKind.photo,
      path: (File(
        '${output.path}/encoded.jpg',
      )..writeAsStringSync('jpeg')).path,
      isOriginal: false,
      byteSize: 4,
    ),
    _ => PreparedMedia(
      kind: PreparedKind.video,
      path: input.path,
      isOriginal: true,
      byteSize: File(input.path).lengthSync(),
      duration: const Duration(seconds: 3),
    ),
  };

  SendRequest request() => SendRequest(
    items: [AttachItems.photo(idAt(0).value), AttachItems.video(idAt(1).value)],
    caption: RichText.empty,
  );

  test('a library video sent as it is is copied out of its lease: its file '
      'outlives the lease, an output the host owns', () async {
    final preparation = AttachPreparation(
      prepare: prepare,
      library: library,
      outputDirectory: output.path,
    );

    final prepared = await preparation.prepareAll(request());

    expect(library.openLeases, 0);
    final video = prepared[idAt(1)]!;
    expect(File(video.path).existsSync(), isTrue);
    expect(File(video.path).parent.path, output.path);
    expect(File(video.path).readAsStringSync(), contains('asset-1'));
    expect(video.isOriginal, isFalse, reason: 'a written output now');
    expect(video.duration, const Duration(seconds: 3));
    expect(
      prepared[idAt(0)]!.path,
      '${output.path}/encoded.jpg',
      reason: 'a written output is kept as made',
    );
  });

  test('without an output folder the output stays the leased file', () async {
    final preparation = AttachPreparation(prepare: prepare, library: library);

    final prepared = await preparation.prepareAll(request());

    expect(prepared[idAt(1)]!.isOriginal, isTrue);
  });
}
