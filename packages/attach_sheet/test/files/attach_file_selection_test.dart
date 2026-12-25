/// The file browser's selection over the open's attach selection.
///
/// **Seam:** `AttachFileSelection`, held to mpx's `FileBrowserSelection`
/// contract and read beside the `AttachSelection` it stands over.
library;

import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';
import 'package:mpx_ui/testing.dart';

FilePick _file(String name, {int size = 10, String? mime}) => FilePick.file(
  IntakeFile(
    source: IntakeSource.path('/files/$name'),
    name: name,
    size: size,
    mimeType: mime,
  ),
);

// The files here are nowhere on the disk.
bool _opens(IntakeFile file) => true;

(AttachSelection, AttachFileSelection) _over({
  AttachLimits limits = const AttachLimits(),
  FileOpens opens = _opens,
}) {
  final selection = AttachSelection(
    policy: const AttachPolicy.android(),
    limits: limits,
  );
  return (
    selection,
    AttachFileSelection(selection, items: IntakeItems(), opens: opens),
  );
}

void main() {
  FileBrowserSelectionContract.run(() {
    final (_, files) = _over(
      limits: const AttachLimits(fileSizeLimit: 1 << 30),
    );
    return FileBrowserSelectionHarness(
      selection: files,
      picks: [
        _file('a.pdf'),
        FilePick.asset(FakeMediaLibrary.assetAt(1)),
        _file('b.mp3', mime: 'audio/mpeg'),
      ],
      refused: (
        _file('big.zip', size: 1 << 31),
        const FileRefusal.host(AttachRefusal.fileTooLarge),
      ),
    );
  });

  test('a file joins as a file or audio, a library item as a file', () {
    final (selection, files) = _over();
    files
      ..toggle(_file('photo.jpg', mime: 'image/jpeg'))
      ..toggle(_file('song.mp3', mime: 'audio/mpeg'))
      ..toggle(FilePick.asset(FakeMediaLibrary.assetAt(3)));
    expect(selection.items.map((item) => item.kind), [
      AttachKind.file,
      AttachKind.audio,
      AttachKind.file,
    ]);
    expect(selection.items.last.source, isA<AttachSource$Library>());
  });

  test('a photo picked elsewhere keeps its kind and its place', () {
    final (selection, files) = _over();
    final asset = FakeMediaLibrary.assetAt(2);
    selection
      ..toggle(
        const AttachItem(
          id: AttachItemId('shot'),
          source: AttachSource.captured('shot'),
          kind: AttachKind.photo,
        ),
      )
      ..toggle(AttachPickerSelection.itemOf(asset));
    files.toggle(_file('a.pdf'));

    expect(files.contains(FilePick.asset(asset)), isTrue);
    expect(files.orderOf(FilePick.asset(asset)), 2);
    expect(files.orderOf(_file('a.pdf')), 3);
    expect(files.picks, [_file('a.pdf')], reason: 'the rest has no file name');
    expect(selection.items[1].kind.isMedia, isTrue);

    files.toggle(FilePick.asset(asset));
    expect(selection.length, 2);
  });

  test('every attach refusal goes to the browser and comes back as it was', () {
    final (capped, atCap) = _over();
    for (var i = 0; i < capped.cap!; i++) {
      atCap.toggle(_file('$i.txt'));
    }
    final cases = {
      AttachRefusal.capReached: (atCap, _file('late.txt')),
      AttachRefusal.emptyFile: (_over().$2, _file('empty.txt', size: 0)),
      AttachRefusal.fileTooLarge: (
        _over(limits: const AttachLimits(fileSizeLimit: 5)).$2,
        _file('big.txt'),
      ),
      AttachRefusal.kindNotAllowed: (
        _over(limits: const AttachLimits(allowedKinds: {AttachKind.photo})).$2,
        _file('a.txt'),
      ),
      AttachRefusal.unreadable: (
        _over(opens: (_) => false).$2,
        _file('locked.txt'),
      ),
    };
    expect(cases.keys, unorderedEquals(AttachRefusal.values));
    for (final MapEntry(key: refusal, value: (files, pick)) in cases.entries) {
      final reason = files.refusalOf(pick);
      expect(reason, FileRefusal.host(refusal));
      expect(AttachFileSelection.attachRefusalOf(reason!), refusal);
      expect(
        files.toggle(pick),
        isA<FileToggle$Refused>().having((r) => r.reason, 'reason', reason),
      );
    }
  });

  test("the browser's own reasons each keep their meaning", () {
    expect(
      [
        const FileRefusal.unreadable(),
        const FileRefusal.filtered(),
        const FileRefusal.empty(),
        const FileRefusal.tooLarge(),
        const FileRefusal.cap(),
      ].map(AttachFileSelection.attachRefusalOf),
      [
        AttachRefusal.unreadable,
        AttachRefusal.kindNotAllowed,
        AttachRefusal.emptyFile,
        AttachRefusal.fileTooLarge,
        AttachRefusal.capReached,
      ],
    );
  });

  test('unreadable is said before empty, size and cap', () {
    final (_, files) = _over(
      limits: const AttachLimits(fileSizeLimit: 5),
      opens: (_) => false,
    );
    for (final size in [0, 10]) {
      expect(
        files.refusalOf(_file('a.txt', size: size)),
        const FileRefusal.host(AttachRefusal.unreadable),
      );
    }
  });

  test('a selected file that stopped opening can still be let go', () {
    var there = true;
    final (selection, files) = _over(opens: (_) => there);
    files.toggle(_file('a.txt'));
    there = false;
    expect(files.refusalOf(_file('a.txt')), isNull);
    expect(files.toggle(_file('a.txt')), isA<FileToggle$Deselected>());
    expect(selection.isEmpty, isTrue);
  });

  test('on the device a file opens while it is there', () {
    final folder = Directory.systemTemp.createTempSync('attach_files');
    addTearDown(() => folder.deleteSync(recursive: true));
    IntakeFile at(String path) =>
        IntakeFile(source: IntakeSource.path(path), name: 'a.txt', size: 1);
    final file = File('${folder.path}/a.txt')..writeAsStringSync('a');
    expect(AttachFileSelection.opensOnDevice(at(file.path)), isTrue);
    expect(
      AttachFileSelection.opensOnDevice(at('${folder.path}/gone.txt')),
      isFalse,
    );
    expect(AttachFileSelection.opensOnDevice(at(folder.path)), isFalse);
    expect(
      AttachFileSelection.opensOnDevice(
        const IntakeFile(
          source: IntakeSource.blob(Object()),
          name: 'a.txt',
          size: 1,
        ),
      ),
      isTrue,
    );
  });
}
