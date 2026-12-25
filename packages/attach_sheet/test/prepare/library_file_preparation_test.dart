/// The preparation of a library photo or video picked to go as a file: its
/// original is read and sent as it is, beside media prepared as media, and
/// the download of an original the cloud holds is the item's progress.
///
/// **Seams:** `AttachPreparation` and `AttachMediaPreparation` over a fake
/// library and a preparer that encodes a photo or a video and leaves a file
/// alone.
library;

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

  setUp(() {
    output = Directory.systemTemp.createTempSync('library_file_preparation_');
  });

  tearDown(() => output.deleteSync(recursive: true));

  FakeMediaLibrary libraryOf({bool cloud = false}) {
    final library = FakeMediaLibrary(
      assets: 3,
      cloudHeld: {if (cloud) FakeMediaLibrary.assetAt(0).id},
      originalDelay: const Duration(milliseconds: 8),
    );
    addTearDown(library.dispose);
    return library;
  }

  final id = FakeMediaLibrary.assetAt(0).id.value;
  final other = FakeMediaLibrary.assetAt(1).id.value;

  var written = 0;
  Future<PreparedMedia> prepare(
    PreparationInput input,
    PreparationIntent intent,
  ) async {
    PreparedMedia encoded(PreparedKind kind) => PreparedMedia(
      kind: kind,
      path: (File(
        '${output.path}/encoded-${written++}',
      )..writeAsStringSync('encoded')).path,
      isOriginal: false,
      byteSize: 7,
    );
    return switch (intent) {
      PreparationIntent$Photo() => encoded(PreparedKind.photo),
      PreparationIntent$Video() => encoded(PreparedKind.video),
      PreparationIntent$File() => PreparedMedia(
        kind: PreparedKind.file,
        path: input.path,
        isOriginal: true,
        byteSize: File(input.path).lengthSync(),
      ),
    };
  }

  AttachPreparation preparationOver(FakeMediaLibrary library) =>
      AttachPreparation(
        prepare: prepare,
        library: library,
        outputDirectory: output.path,
      );

  SendRequest request(List<AttachItem> items) =>
      SendRequest(items: items, caption: RichText.empty);

  test('the original is read for a library file, photo or video, whatever '
      'the quality asked for; media in the same send is encoded', () async {
    final library = libraryOf();
    final photo = AttachItems.photo(id).asFile();
    final video = AttachItems.video(
      FakeMediaLibrary.assetAt(2).id.value,
    ).asFile();
    final media = AttachItems.photo(other);

    final prepared = await preparationOver(library).prepareAll(
      SendRequest(
        items: [photo, media, video],
        caption: RichText.empty,
        options: const SendOptions(highQuality: true),
      ),
    );

    String sent(AttachItem item) =>
        File(prepared[item.id]!.path).readAsStringSync();
    expect(sent(photo), 'original $id');
    expect(sent(video), 'original ${video.id}');
    expect(sent(media), 'encoded');
    expect(prepared[photo.id]!.kind, PreparedKind.file);
    expect(library.openLeases, 0);
  });

  test("a cloud-held original's download is the item's share of the whole; "
      'the whole is reached once, with the last item', () async {
    final shares = <double>[];
    await preparationOver(libraryOf(cloud: true)).prepareAll(
      request([AttachItems.photo(id).asFile()]),
      onProgress: shares.add,
    );

    expect(shares, [...shares]..sort());
    expect(shares.where((s) => s > 0 && s < 1), hasLength(greaterThan(1)));
    expect(shares.where((s) => s == 1), hasLength(1));
    expect(shares.last, 1);
  });

  test('two items: the download moves its own half only', () async {
    final shares = <double>[];
    await preparationOver(libraryOf(cloud: true)).prepareAll(
      request([AttachItems.photo(id).asFile(), AttachItems.photo(other)]),
      onProgress: shares.add,
    );

    expect(shares, [...shares]..sort());
    expect(shares.toSet(), hasLength(greaterThan(2)));
    expect(shares.last, 1);
  });

  group("as a publish job's preparation", () {
    Future<List<double>> progressOf(
      AttachItem item, {
      required bool cloud,
    }) async {
      final attach = preparationOver(libraryOf(cloud: cloud));
      final handle = AttachMediaPreparation(() => attach).prepare(
        attach.inputOf(item)!,
        AttachPreparation.intentOf(item, const SendOptions()),
      );
      final heard = <double>[];
      handle.progress.addListener(() => heard.add(handle.progress.value));
      await handle.result;
      return heard;
    }

    test('the download is the progress, whole only with the result', () async {
      final heard = await progressOf(
        AttachItems.photo(id).asFile(),
        cloud: true,
      );
      expect(heard, [...heard]..sort());
      expect(heard.where((s) => s > 0 && s < 1), hasLength(greaterThan(1)));
      expect(heard.where((s) => s == 1), hasLength(1));
    });

    test('an original on the device has none to tell, nor has media, whose '
        'encoding comes after the download', () async {
      expect(await progressOf(AttachItems.photo(id).asFile(), cloud: false), [
        1,
      ]);
      expect(await progressOf(AttachItems.photo(id), cloud: true), [1]);
    });

    test('a cancel during the download ends the progress', () async {
      final attach = preparationOver(libraryOf(cloud: true));
      final item = AttachItems.photo(id).asFile();
      final handle = AttachMediaPreparation(
        () => attach,
      ).prepare(attach.inputOf(item)!, const PreparationIntent.file());
      final heard = <double>[];
      handle.progress.addListener(() {
        heard.add(handle.progress.value);
        handle.cancel();
      });

      await expectLater(handle.result, throwsA(const PreparationCancelled()));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(heard, hasLength(1));
    });
  });
}
