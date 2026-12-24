import 'dart:typed_data';

import 'package:attach_model/src/draft/draft_files.dart';
import 'package:attach_model/src/item/attach_item.dart';
import 'package:test/test.dart';

/// The behaviour every [DraftFiles] must have, as a test suite to run against
/// an implementation.
abstract final class DraftFilesContract {
  /// Runs the contract against the directories [create] returns, a new and
  /// empty one per test.
  static void run(DraftFiles Function() create) {
    group('DraftFiles contract', () {
      late DraftFiles files;

      setUp(() => files = create());

      test('reads back what was written', () async {
        final bytes = Uint8List.fromList([0, 1, 254, 255]);
        final empty = await files.write(Uint8List(0));
        final file = await files.write(bytes);

        expect(await files.read(file), bytes);
        expect(await files.read(empty), isEmpty);
      });

      test('names every file apart, also after a delete', () async {
        final first = await files.write(Uint8List(1));
        final second = await files.write(Uint8List(1));
        await files.delete(second);
        final third = await files.write(Uint8List(1));

        expect({first, second, third}, hasLength(3));
        expect(EditFile.isValid(first.name), isTrue);
      });

      test('deletes one file and only that one', () async {
        final kept = await files.write(Uint8List(1));
        final gone = await files.write(Uint8List(2));
        await files.delete(gone);

        expect(await files.read(gone), isNull);
        expect(await files.read(kept), hasLength(1));
      });

      test('a file that is not there reads as null and deletes as '
          'nothing', () async {
        final file = EditFile('never-written');

        expect(await files.read(file), isNull);
        await files.delete(file);
      });
    });
  }
}
