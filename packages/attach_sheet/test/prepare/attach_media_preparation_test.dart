/// The attach preparation as a publish job's preparation stage: an item's
/// source is named by the input `AttachPreparation.inputOf` gives it, and
/// read (a library original leased, a capture's file leased) only when the
/// job prepares it.
///
/// **Seam:** `AttachMediaPreparation` over an `AttachPreparation` with a
/// scripted preparer and a fake library; held to `MediaPreparationContract`.
library;

import 'dart:async';
import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_library/testing.dart';

void main() {
  late Directory output;
  late FakeMediaLibrary library;

  setUp(() {
    output = Directory.systemTemp.createTempSync('attach_media_preparation_');
    library = FakeMediaLibrary(assets: 3);
  });

  tearDown(() async {
    await library.dispose();
    if (output.existsSync()) output.deleteSync(recursive: true);
  });

  // A photo is encoded into the output folder; a file that is not there
  // cannot be prepared.
  var written = 0;
  Future<PreparedMedia> prepare(
    PreparationInput input,
    PreparationIntent intent,
  ) async {
    final source = File(input.path);
    if (!source.existsSync()) throw const FileSystemException('missing');
    return PreparedMedia(
      kind: PreparedKind.photo,
      path: (File(
        '${output.path}/encoded-${written++}.jpg',
      )..writeAsBytesSync(source.readAsBytesSync())).path,
      isOriginal: false,
      byteSize: source.lengthSync(),
    );
  }

  AttachPreparation attachPreparation({int concurrency = 10}) =>
      AttachPreparation(
        prepare: prepare,
        library: library,
        outputDirectory: output.path,
        concurrency: concurrency,
      );

  MediaPreparationContract.run(
    () => MediaPreparationHarness(
      preparation: AttachMediaPreparation(attachPreparation),
      input: attachPreparation().inputOf(
        AttachItems.photo(FakeMediaLibrary.assetAt(0).id.value),
      )!,
      intent: const PreparationIntent.photo(),
      unpreparable: const PreparationInput('/no/such/file.jpg'),
    ),
  );

  test('a library item is named by its key and read only when prepared: '
      'its original leased, prepared and given back', () async {
    final item = AttachItems.photo(FakeMediaLibrary.assetAt(1).id.value);
    final input = attachPreparation().inputOf(item)!;
    expect(File(input.path).existsSync(), isFalse, reason: 'a key, no file');
    expect(library.openLeases, 0);

    final media = await AttachMediaPreparation(
      attachPreparation,
    ).prepare(input, const PreparationIntent.photo()).result;

    expect(File(media.path).readAsStringSync(), contains('asset-1'));
    expect(library.openLeases, 0, reason: 'the lease given back');
  });

  test('items wait their turn: no more are read at once than the '
      "preparation's concurrency", () async {
    final slow = FakeMediaLibrary(
      assets: 3,
      originalDelay: const Duration(milliseconds: 20),
    );
    addTearDown(slow.dispose);
    final preparation = AttachMediaPreparation(
      () => AttachPreparation(
        prepare: prepare,
        library: slow,
        outputDirectory: output.path,
        concurrency: 1,
      ),
    );
    var most = 0;
    final timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
      if (slow.openLeases > most) most = slow.openLeases;
    });
    addTearDown(timer.cancel);

    await Future.wait([
      for (var i = 0; i < 3; i++)
        preparation
            .prepare(
              attachPreparation().inputOf(
                AttachItems.photo(FakeMediaLibrary.assetAt(i).id.value),
              )!,
              const PreparationIntent.photo(),
            )
            .result,
    ]);

    expect(most, 1);
  });

  test('a file item is named by its path', () {
    const item = AttachItem(
      id: AttachItemId('f'),
      source: AttachSource.file('/picked/a.pdf'),
      kind: AttachKind.file,
      facts: AttachFacts(mimeType: 'application/pdf', byteSize: 12),
    );

    expect(
      attachPreparation().inputOf(item),
      const PreparationInput(
        '/picked/a.pdf',
        mimeType: 'application/pdf',
        byteSize: 12,
      ),
    );
  });
}
