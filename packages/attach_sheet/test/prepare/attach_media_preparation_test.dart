/// The attach preparation as a publish job's preparation stage: an item's
/// source is named by the input `AttachPreparation.inputOf` gives it, and
/// read (a library original leased, a capture's file leased) only when the
/// job prepares it.
///
/// **Seam:** `AttachMediaPreparation` over an `AttachPreparation` with a
/// scripted preparer and a fake library; held to `MediaPreparationContract`.
library;

import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;
import 'package:mpx_library/mpx_library.dart';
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
    // Counted where an item is read, not by polling: a lease is open for
    // well under a millisecond, and a periodic sample under load missed it
    // (most stayed 0). Each item holds its turn for a while, so items let
    // in together would be seen together.
    var reading = 0;
    var most = 0;
    var mostLeases = 0;
    final preparation = AttachMediaPreparation(
      () => AttachPreparation(
        prepare: (input, intent) async {
          reading++;
          if (reading > most) most = reading;
          if (slow.openLeases > mostLeases) mostLeases = slow.openLeases;
          try {
            await Future<void>.delayed(const Duration(milliseconds: 5));
            return await prepare(input, intent);
          } finally {
            reading--;
          }
        },
        library: slow,
        outputDirectory: output.path,
        concurrency: 1,
      ),
    );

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

    expect(most, 1, reason: 'one item read at a time');
    expect(mostLeases, 1, reason: 'one original leased at a time');
  });

  group('a library source that cannot be read fails its item by why', () {
    Future<Object?> failureOf(MediaLibrary library) async {
      final preparation = AttachMediaPreparation(
        () => AttachPreparation(
          prepare: prepare,
          library: library,
          outputDirectory: output.path,
        ),
      );
      try {
        await preparation
            .prepare(
              attachPreparation().inputOf(
                AttachItems.photo(FakeMediaLibrary.assetAt(0).id.value),
              )!,
              const PreparationIntent.photo(),
            )
            .result;
        return null;
      } on Object catch (error) {
        return error;
      }
    }

    test('an asset the library no longer holds: its source is lost', () async {
      library.remove({FakeMediaLibrary.assetAt(0).id});
      expect(await failureOf(library), const PreparationFailed('sourceLost'));
    });

    test('a cloud original that would not download: the network, told as '
        'a source that would not download', () async {
      final diagnostics = RecordingDiagnostics.install();
      expect(
        await failureOf(_UndownloadableLibrary()),
        const PreparationFailed('network'),
      );
      expect(
        [
          for (final e in diagnostics.whereOp(AttachSendOp.sourceResolved))
            (e.level, e.fields['source'], e.fields['result']),
        ],
        [(ChatEventLevel.warning, 'library', 'downloadFailed')],
      );
    });

    test('no library to read it from: unavailable', () async {
      final preparation = AttachMediaPreparation(
        () => AttachPreparation(prepare: prepare),
      );
      await expectLater(
        preparation
            .prepare(
              attachPreparation().inputOf(
                AttachItems.photo(FakeMediaLibrary.assetAt(0).id.value),
              )!,
              const PreparationIntent.photo(),
            )
            .result,
        throwsA(const PreparationFailed('unavailable')),
      );
    });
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

// A library whose every original is in the cloud and does not download
// (offline): only `original` is read here.
final class _UndownloadableLibrary implements MediaLibrary {
  @override
  Future<LibraryFileLease> original(
    LibraryAssetId asset, {
    FetchProgress? onProgress,
    CancellationToken? cancellation,
  }) async => throw LibraryDownloadFailed(asset, 'offline');

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
