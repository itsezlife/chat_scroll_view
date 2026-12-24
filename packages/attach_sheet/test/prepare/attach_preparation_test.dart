import 'dart:io';

import 'package:attach_model/attach_model.dart' hide EditFiles;
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_capture/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;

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

  test('a video sent as it is is kept in an output folder that is not '
      'there yet: the folder is made', () async {
    final missing = '${output.path}/not/made/yet';
    final preparation = AttachPreparation(
      prepare: prepare,
      library: library,
      outputDirectory: missing,
    );

    final video = await preparation.prepareInput(
      preparation.inputOf(AttachItems.video(idAt(1).value))!,
      const PreparationIntent.video(),
    );

    expect(video, isNotNull);
    expect(File(video!.path).parent.path, missing);
    expect(File(video.path).readAsStringSync(), contains('asset-1'));
  });

  test('without an output folder the output stays the leased file', () async {
    final preparation = AttachPreparation(prepare: prepare, library: library);

    final prepared = await preparation.prepareAll(request());

    expect(prepared[idAt(1)]!.isOriginal, isTrue);
  });

  test("a capture's source is told: leased from the capture cache, or "
      'missing as a warning when its bytes are gone', () async {
    final diagnostics = RecordingDiagnostics.install();
    final held = MediaKey.local('00000000-0000-4000-8000-000000000001');
    final gone = MediaKey.local('00000000-0000-4000-8000-000000000002');
    final shot = File('${output.path}/shot.mp4')..writeAsStringSync('video');
    final read = <String>[];
    final preparation = AttachPreparation(
      prepare: (input, intent) async {
        read.add(input.path);
        return PreparedMedia(
          kind: PreparedKind.video,
          path: input.path,
          isOriginal: false,
          byteSize: 5,
        );
      },
      capturedFile: (key) async =>
          key == held ? (path: shot.path, release: () async {}) : null,
    );

    await preparation.prepareInput(
      PreparationInput(held.encoded),
      const PreparationIntent.video(),
    );
    await preparation.prepareInput(
      PreparationInput(gone.encoded),
      const PreparationIntent.video(),
    );

    expect(read.first, shot.path);
    final events = diagnostics.whereOp(AttachSendOp.sourceResolved);
    expect(
      [
        for (final e in events)
          (e.level, e.correlation.mediaKey, e.fields['result']),
      ],
      [
        (ChatEventLevel.debug, held.encoded, 'leased'),
        (ChatEventLevel.warning, gone.encoded, 'missing'),
      ],
    );
    expect(events.every((e) => e.category == ChatEventCategory.attach), isTrue);
  });

  group('an edited photo', () {
    late Directory edits;
    late AttachEditFiles files;
    final name = RecipeAssetId('edit-1.jpg');

    setUp(() {
      edits = Directory('${output.path}/edits')..createSync();
      files = AttachEditFiles(EditFiles.directory(edits.path));
      File('${edits.path}/${name.value}').writeAsStringSync('rendered');
    });

    AttachItem edited() => AttachItems.photo(idAt(0).value).copyWith(
      edits: ItemEdits(recipe: const [1], files: [EditFile(name.value)]),
      derived: DerivedOutput(
        localKey: EditedKeys.keyOf(name).encoded,
        thumbnailKey: EditedKeys.keyOf(name).encoded,
        dimensions: const AttachDimensions(640, 480),
      ),
    );

    AttachPreparation real() => AttachPreparation.withPreparer(
      MediaPreparer(
        codec: FakePreparationCodec(
          stills: {
            '${edits.path}/${name.value}': const StillSource(
              // Far over every send size: still sent as it is.
              dimensions: MediaDimensions(9000, 6000),
              byteSize: 90000000,
              mimeType: 'image/jpeg',
            ),
          },
        ),
        transcoder: FakeTranscoder(),
        outputDirectory: output.path,
      ),
      PreparationPolicy.forPlatform(TargetPlatform.android),
      // No library: a read of the original would leave the item out.
      edits: files.directory,
    );

    for (final options in const [
      SendOptions(),
      SendOptions(highQuality: true),
      SendOptions(asFiles: true),
    ]) {
      test('goes as the editor made it, byte for byte, without a read of its '
          'original: $options', () async {
        final done = await real().prepareAll(
          SendRequest(
            items: [edited()],
            caption: RichText.empty,
            options: options,
          ),
        );
        final media = done[idAt(0)]!;
        expect(File(media.path).readAsStringSync(), 'rendered');
        expect(media.isOriginal, isTrue, reason: 'not an output to delete');
      });
    }

    test('whose file is gone is not sent as its original', () async {
      File('${edits.path}/${name.value}').deleteSync();
      await expectLater(
        real().prepareSource(
          real().inputOf(edited())!,
          const PreparationIntent.photo(),
        ),
        throwsA(
          isA<PreparationFailed>().having((e) => e.code, 'code', 'sourceLost'),
        ),
      );
    });

    test('goes under its name with the ending of what it became', () {
      AttachItem named(String? name) =>
          edited().copyWith(facts: AttachFacts(name: name));
      expect(AttachPreparation.fileNameOf(named('IMG_1.HEIC')), 'IMG_1.jpg');
      expect(AttachPreparation.fileNameOf(named('photo')), 'photo.jpg');
      expect(AttachPreparation.fileNameOf(named(null)), isNull);
      expect(
        AttachPreparation.fileNameOf(named('IMG_1.HEIC').withoutEdits()),
        'IMG_1.HEIC',
      );
    });
  });

  test('a photo that is not edited is named by its source, as ever', () {
    final preparation = AttachPreparation(prepare: prepare, library: library);
    expect(
      preparation.inputOf(AttachItems.photo(idAt(0).value))!.path,
      LibraryKeys.keyOf(FakeMediaLibrary.assetAt(0).id).encoded,
    );
  });
}
