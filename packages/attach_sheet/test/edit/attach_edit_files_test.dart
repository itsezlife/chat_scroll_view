/// The files of the edits: both contracts, and who deletes what.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart' as model;
import 'package:attach_model/testing.dart' as model_testing;
import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_editor/testing.dart';

/// Who names the file when the row's side lets it go.
typedef _Row = ({String lets, bool drafted, bool held, bool sent, bool goes});

void main() {
  Directory temporary() {
    final root = Directory.systemTemp.createTempSync('attach_edit_files_');
    addTearDown(() => root.deleteSync(recursive: true));
    return root;
  }

  group('as the drafts use them, on disk', () {
    model_testing.DraftFilesContract.run(
      () => AttachEditFiles(EditFiles.directory(temporary().path)).drafts,
    );
  });
  group('as the drafts use them, in memory', () {
    model_testing.DraftFilesContract.run(
      () => AttachEditFiles(EditFiles.memory()).drafts,
    );
  });
  group('as an editor uses them', () {
    EditFilesContract.run(
      () => AttachEditFiles(EditFiles.directory(temporary().path)).hold(),
    );
  });

  final name = RecipeAssetId('edit-1.jpg');
  final file = model.EditFile('edit-1.jpg');

  const table = <_Row>[
    (lets: 'editor', drafted: false, held: false, sent: false, goes: true),
    (lets: 'editor', drafted: true, held: false, sent: false, goes: false),
    (lets: 'editor', drafted: false, held: true, sent: false, goes: false),
    (lets: 'editor', drafted: false, held: false, sent: true, goes: false),
    // The draft that lets go is not asked: it no longer names the file.
    (lets: 'draft', drafted: false, held: false, sent: false, goes: true),
    (lets: 'draft', drafted: false, held: true, sent: false, goes: false),
    (lets: 'draft', drafted: false, held: false, sent: true, goes: false),
    (lets: 'host', drafted: false, held: false, sent: false, goes: true),
    (lets: 'host', drafted: false, held: true, sent: false, goes: false),
    (lets: 'host', drafted: false, held: false, sent: true, goes: false),
    (lets: 'sweep', drafted: false, held: false, sent: false, goes: true),
    (lets: 'sweep', drafted: true, held: false, sent: false, goes: false),
    (lets: 'sweep', drafted: false, held: true, sent: false, goes: false),
    (lets: 'sweep', drafted: false, held: false, sent: true, goes: false),
  ];
  for (final row in table) {
    test('${row.lets} lets go; drafted ${row.drafted}, held ${row.held}, '
        'sent ${row.sent}: ${row.goes ? 'deleted' : 'kept'}', () async {
      final directory = FakeEditFiles({name: Uint8List(1)});
      final files = AttachEditFiles(
        directory,
        sent: () async => {if (row.sent) file},
      );
      Future<Set<model.EditFile>> drafted() async => {if (row.drafted) file};
      if (row.held) files.hold(files: [file]);

      await switch (row.lets) {
        'editor' => files.hold(files: [file], drafted: drafted).dispose(),
        'draft' => files.drafts.delete(file),
        'host' => files.letGo({file}),
        _ => files.sweep(drafted),
      };

      expect(directory.files.containsKey(name), !row.goes);
    });
  }

  test('when what was sent cannot be read, nothing is deleted', () async {
    final directory = FakeEditFiles({name: Uint8List(1)});
    final files = AttachEditFiles(
      directory,
      sent: () async => throw StateError('no database'),
    );
    await files.sweep(() async => const {});
    await files.letGo({file});
    expect(directory.files, contains(name));
  });

  test('a file written while a sweep asks around is not swept', () async {
    final directory = FakeEditFiles({name: Uint8List(1)});
    final files = AttachEditFiles(directory);
    final late = RecipeAssetId('edit-2.jpg');
    await files.sweep(() async {
      await directory.write(late, Uint8List(1));
      return const {};
    });
    expect(directory.files.keys, [late]);
  });

  test('a file an encoder is to write at its path is held from then', () async {
    final directory = FakeEditFiles();
    final files = AttachEditFiles(directory);
    final hold = files.hold()..pathOf(name);
    await directory.write(name, Uint8List(1));
    await files.sweep(() async => const {});
    expect(directory.files, contains(name));
    await hold.dispose();
    expect(directory.files, isEmpty);
  });
}
