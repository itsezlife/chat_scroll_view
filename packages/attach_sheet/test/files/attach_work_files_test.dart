/// The sweep of a work folder at start: what goes, and what never does.
library;

import 'dart:io';

import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

/// Who names the file, and when it was written.
enum _Namer { nobody, somebody, unreadable }

typedef _Row = ({bool earlier, _Namer namer, bool goes});

void main() {
  late Directory folder;
  // The files are written now, so a run is told apart by when it began.
  final now = DateTime.now();
  final later = now.add(const Duration(hours: 1));
  final before = now.subtract(const Duration(hours: 1));

  setUp(() {
    folder = Directory.systemTemp.createTempSync('attach_work_');
    addTearDown(() => folder.deleteSync(recursive: true));
  });

  File put(String name) =>
      File('${folder.path}/$name')..writeAsStringSync(name);

  const table = <_Row>[
    (earlier: true, namer: _Namer.nobody, goes: true),
    (earlier: true, namer: _Namer.somebody, goes: false),
    (earlier: true, namer: _Namer.unreadable, goes: false),
    (earlier: false, namer: _Namer.nobody, goes: false),
    (earlier: false, namer: _Namer.somebody, goes: false),
    (earlier: false, namer: _Namer.unreadable, goes: false),
  ];
  for (final row in table) {
    test('of ${row.earlier ? 'an earlier' : 'this'} run, named by '
        '${row.namer.name}: ${row.goes ? 'deleted' : 'kept'}', () async {
      final file = put('prepared-1.jpg');

      await AttachWorkFiles(
        folder.path,
        startedAt: row.earlier ? later : before,
      ).sweep(
        () async => switch (row.namer) {
          _Namer.nobody => const {},
          _Namer.somebody => {file.path},
          _Namer.unreadable => throw const FormatException('a draft'),
        },
      );

      expect(file.existsSync(), !row.goes);
    });
  }

  test('a file is known by its name where the folder has moved', () async {
    final file = put('prepared-1.jpg');
    final other = put('prepared-2.jpg');
    await AttachWorkFiles(
      folder.path,
      startedAt: later,
    ).sweep(() async => {'/container-of-before/attach/prepared-1.jpg'});
    expect((file.existsSync(), other.existsSync()), (true, false));
  });

  test('a copy that kept the time of its original is of this run', () async {
    final file = put('kept-1.jpg')..setLastModifiedSync(DateTime(2020));
    await AttachWorkFiles(folder.path, startedAt: before).sweep();
    expect(file.existsSync(), isTrue);
  });

  test('nobody is asked about an empty folder, one that is not there, and '
      'none at all', () async {
    Future<Set<String>> asked() => fail('There is nothing to ask about.');
    for (final path in [folder.path, '${folder.path}/none', '']) {
      await AttachWorkFiles(path, startedAt: later).sweep(asked);
    }
  });

  test('a folder in it stays', () async {
    final inner = Directory('${folder.path}/inner')..createSync();
    await AttachWorkFiles(folder.path, startedAt: later).sweep();
    expect(inner.existsSync(), isTrue);
  });
}
