/// The file browser's selection over the open's attach selection.
///
/// **Seam:** `AttachFileSelection`, held to mpx's `FileBrowserSelection`
/// contract and read beside the `AttachSelection` it stands over.
library;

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

(AttachSelection, AttachFileSelection) _over({
  AttachLimits limits = const AttachLimits(),
}) {
  final selection = AttachSelection(
    policy: const AttachPolicy.android(),
    limits: limits,
  );
  return (selection, AttachFileSelection(selection, items: IntakeItems()));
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
      refused: (_file('big.zip', size: 1 << 31), FileRefusal.tooLarge),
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
    expect(files.picks.indexOf(FilePick.asset(asset)), 1);
    expect(files.picks.indexOf(_file('a.pdf')), 2);
    expect(selection.items[1].kind.isMedia, isTrue);

    files.toggle(FilePick.asset(asset));
    expect(selection.length, 2);
  });

  test('every attach refusal is one the browser knows, and back', () {
    final (capped, atCap) = _over();
    for (var i = 0; i < capped.cap!; i++) {
      atCap.toggle(_file('$i.txt'));
    }
    final cases = {
      AttachRefusal.capReached: (atCap, _file('late.txt'), FileRefusal.cap),
      AttachRefusal.emptyFile: (
        _over().$2,
        _file('empty.txt', size: 0),
        FileRefusal.empty,
      ),
      AttachRefusal.fileTooLarge: (
        _over(limits: const AttachLimits(fileSizeLimit: 5)).$2,
        _file('big.txt'),
        FileRefusal.tooLarge,
      ),
      AttachRefusal.kindNotAllowed: (
        _over(limits: const AttachLimits(allowedKinds: {AttachKind.photo})).$2,
        _file('a.txt'),
        FileRefusal.filtered,
      ),
    };
    expect(cases.keys, unorderedEquals(AttachRefusal.values));
    for (final MapEntry(key: refusal, value: (files, pick, reason))
        in cases.entries) {
      expect(files.refusalOf(pick), reason);
      expect(AttachFileSelection.attachRefusalOf(reason), refusal);
    }
  });
}
