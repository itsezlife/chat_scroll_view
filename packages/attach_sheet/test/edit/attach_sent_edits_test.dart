/// The edits of what was sent: how long they are kept, and an edited photo
/// whose rendered file is gone.
///
/// **Seam:** [AttachSentEdits] over real files, with an item edited in the
/// editor.
library;

import 'dart:convert';
import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import 'attach_edit_driver.dart';

/// What is gone besides the rendered file, and what the photo is then.
typedef _Row = ({String gone, AttachEditRemake result});

void main() {
  late AttachEditDriver d;
  late FakeKeyValueStore storage;

  AttachSentEdits sentEdits({MediaLibrary? library}) => AttachSentEdits(
    storage: storage,
    files: d.files,
    encoder: d.encoder,
    library: () => library ?? d.library,
  );

  // An edited photo, its editor closed: only what is named keeps its files.
  Future<AttachItem> edited(WidgetTester tester) async {
    d = await AttachEditDriver.create(tester);
    storage = FakeKeyValueStore();
    final editor = d.editor();
    await d.edit(editor, FakeMediaLibrary.assetAt(0));
    final item = d.selection.items.single;
    d.sent = item.edits!.files.toSet();
    await d.real(editor.dispose);
    return item;
  }

  File rendered(RecipeAssetId file) => File(d.files.directory.pathOf(file)!);

  const table = <_Row>[
    (gone: 'nothing', result: AttachEditRemake.made),
    (gone: 'the recipe', result: AttachEditRemake.lost),
    (gone: 'the original', result: AttachEditRemake.lost),
    (gone: 'the library', result: AttachEditRemake.lost),
    (gone: 'the network', result: AttachEditRemake.unavailable),
    (gone: 'the disk space', result: AttachEditRemake.unavailable),
  ];
  for (final row in table) {
    testWidgets('its file gone, and ${row.gone}: ${row.result.name}', (
      tester,
    ) async {
      final item = await edited(tester);
      final file = AttachEditResults.fileOf(item.derived!.localKey)!;
      if (row.gone != 'the recipe') {
        await d.real(() => sentEdits().keep(item));
      }
      rendered(file).deleteSync();
      final made = d.encoder.inner.requests.length;
      final lent = d.library.lent;
      if (row.gone == 'the original') d.library.fails = true;
      if (row.gone == 'the disk space') {
        d.encoder.inner.failure = const PixelEncodeFailed(
          PixelEncodeFailed.unwritable,
        );
      }

      // As after a restart.
      final result = await d.real(
        () => AttachSentEdits(
          storage: storage,
          files: d.files,
          encoder: d.encoder,
          library: () => switch (row.gone) {
            'the library' => null,
            'the network' => _Offline(d.library),
            _ => d.library,
          },
        ).make(file),
      );

      expect(result, row.result);
      expect(rendered(file).existsSync(), row.result == AttachEditRemake.made);
      expect(d.library.lent, lent, reason: 'the original is given back');
      expect(
        d.names.where((name) => name.startsWith('remade-')),
        isEmpty,
        reason: 'no half-made file stays',
      );
      if (row.result == AttachEditRemake.made) {
        final [first, again] = d.encoder.inner.requests.sublist(made - 1);
        expect(again.pixels.size, first.pixels.size);
        expect(again.format, first.format);
        expect(again.quality, first.quality);
      }
    });
  }

  testWidgets('a burst makes it once; one that is there is not made', (
    tester,
  ) async {
    final item = await edited(tester);
    final file = AttachEditResults.fileOf(item.derived!.localKey)!;
    final edits = sentEdits();
    await d.real(() => edits.keep(item));
    final made = d.encoder.inner.requests.length;

    expect(await d.real(() => edits.make(file)), AttachEditRemake.made);
    expect(d.encoder.inner.requests, hasLength(made));

    rendered(file).deleteSync();
    await d.real(
      () => Future.wait([for (var i = 0; i < 5; i++) edits.make(file)]),
    );
    expect(d.encoder.inner.requests, hasLength(made + 1));
  });

  testWidgets("a draft's photo is made again from its own edits", (
    tester,
  ) async {
    final item = await edited(tester);
    final file = AttachEditResults.fileOf(item.derived!.localKey)!;
    final edits = sentEdits();
    rendered(file).deleteSync();
    expect(await d.real(() => edits.makeOf(item)), AttachEditRemake.made);
    expect(rendered(file).existsSync(), isTrue);

    expect(
      await d.real(
        () => edits.makeOf(item.copyWith(derived: const DerivedOutput())),
      ),
      AttachEditRemake.lost,
      reason: 'applied when it is prepared: it has no picture of its own',
    );
  });

  testWidgets('a picture chosen for a lost edit takes its file; what is no '
      'picture does not', (tester) async {
    final item = await edited(tester);
    final file = AttachEditResults.fileOf(item.derived!.localKey)!;
    final edits = sentEdits();
    rendered(file).deleteSync();

    final text = utf8.encode('text');
    final picture = File(d.picture).readAsBytesSync();
    expect(await d.real(() => edits.replace(file, text)), isFalse);
    expect(rendered(file).existsSync(), isFalse);

    expect(await d.real(() => edits.replace(file, picture)), isTrue);
    expect(rendered(file).existsSync(), isTrue);
  });

  testWidgets('kept, the item names its files and its original; dropped, those '
      'nothing else names go', (tester) async {
    final item = await edited(tester);
    final photo = AttachItem(
      id: item.id,
      source: AttachSource.file(d.picture),
      kind: item.kind,
      edits: item.edits,
      derived: item.derived,
    );
    final edits = sentEdits();
    final files = item.edits!.files.toSet();
    await d.real(() => edits.keep(photo));

    expect(await d.real(() => edits.filesOf(files)), files);
    expect(await d.real(() => edits.originalsOf(files)), {d.picture});
    expect(await d.real(() => edits.originalsOf({EditFile('other')})), isNull);

    d.sent = const {};
    await d.real(() => edits.drop(files));
    expect(await d.real(() => edits.filesOf(files)), isEmpty);
    expect(await d.real(() => edits.originalsOf(files)), isNull);
    expect(d.names, isEmpty);
  });

  testWidgets('dropped while what is sent asks it for its files, it answers', (
    tester,
  ) async {
    final item = await edited(tester);
    final rendered = item.edits!.files.toSet();
    late final AttachSentEdits edits;
    final files = AttachEditFiles(
      d.files.directory,
      sent: () => edits.filesOf(rendered),
    );
    edits = AttachSentEdits(storage: storage, files: files, encoder: d.encoder);
    await d.real(() => edits.keep(item));
    await d.real(() => edits.drop(rendered));
    expect(d.names, isEmpty);
  });

  testWidgets("a job's preparation makes the missing file again, and says why "
      'when it cannot', (tester) async {
    final item = await edited(tester);
    final file = AttachEditResults.fileOf(item.derived!.localKey)!;
    final edits = sentEdits();
    await d.real(() => edits.keep(item));
    AttachPreparation preparation(RemakeEditedFile? remake) =>
        AttachPreparation(
          prepare: (input, intent) async => PreparedMedia(
            kind: PreparedKind.photo,
            path: input.path,
            isOriginal: true,
            byteSize: File(input.path).lengthSync(),
            mimeType: 'image/jpeg',
          ),
          editedFile: d.files.directory.pathOf,
          remakeEdited: remake,
        );
    final input = PreparationInput(item.derived!.localKey!);
    Matcher failsAs(String code) => throwsA(
      isA<PreparationFailed>().having((error) => error.code, 'code', code),
    );

    rendered(file).deleteSync();
    await d.real(() async {
      const photo = PreparationIntent.photo();
      await expectLater(
        preparation(null).startSource(input, photo).result,
        failsAs('sourceLost'),
      );
      await expectLater(
        preparation(
          (_) async => AttachEditRemake.unavailable,
        ).startSource(input, photo).result,
        failsAs('unavailable'),
      );
      final prepared = await preparation(
        edits.make,
      ).startSource(input, photo).result;
      expect(prepared.path, rendered(file).path);
    });
  });
}

/// A library whose originals are in the cloud, with no network.
base class _Offline extends PictureLibrary {
  _Offline(PictureLibrary inner) : super(inner.fake, inner.picture);

  @override
  Future<LibraryFileLease> original(
    LibraryAssetId asset, {
    FetchProgress? onProgress,
    CancellationToken? cancellation,
  }) async => throw LibraryDownloadFailed(asset, 'offline');
}
