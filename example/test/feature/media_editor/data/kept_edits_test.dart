/// The app's record of the pictures made for it.
///
/// **Seam:** [KeptEditsCodec] and [KeptEdits] over a fake key-value store.
library;

import 'dart:convert';

import 'package:attach_model/attach_model.dart' show EditFile;
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final avatar = KeptPicture(file: EditFile('a.jpg'), width: 800, height: 800);
  final wallpaper = KeptPicture(
    file: EditFile('w.jpg'),
    width: 1080,
    height: 2400,
    color: const Color(0xFF00A0FF),
  );
  final sticker = KeptPicture(file: EditFile('s.png'), width: 512, height: 512);
  final other = KeptPicture(
    file: EditFile('t.png'),
    width: 512,
    height: 512,
    animation: EditFile('t.webm'),
  );
  const codec = KeptEditsCodec();

  group('the record', () {
    test('comes back as it went', () {
      for (final record in [
        const KeptEditsRecord(),
        KeptEditsRecord(
          avatar: avatar,
          wallpaper: wallpaper,
          stickers: [sticker, other],
        ),
      ]) {
        expect(codec.decode(codec.encode(record)), record);
      }
    });

    test('kept on devices decodes, and is written the same', () {
      const kept =
          '{"avatar":{"file":"a.jpg","width":8,"height":9},'
          '"wallpaper":{"file":"w.jpg","width":10,"height":20,'
          '"color":"00a0ff"},"stickers":[{"file":"t.png","width":5,'
          '"height":5,"animation":"t.webm"}]}';

      final record = codec.decode(kept);

      expect(record.avatar?.file, EditFile('a.jpg'));
      expect(record.wallpaper?.color, const Color(0xFF00A0FF));
      expect(record.stickers.single.animation, EditFile('t.webm'));
      expect(codec.encode(record), kept);
      expect(() => codec.decode('nope'), throwsFormatException);
    });

    const good = {'file': 'a.jpg', 'width': 8, 'height': 8};
    for (final (json, field) in <(Object?, String)>[
      ([], 'object'),
      (<String, Object?>{}, 'stickers'),
      ({'stickers': 3}, 'stickers'),
      (
        {
          'stickers': [
            {...good, 'width': '8'},
          ],
        },
        'stickers.width',
      ),
      ({'stickers': const <Object?>[], 'avatar': 'a.jpg'}, 'avatar'),
      (
        {
          'stickers': const <Object?>[],
          'avatar': {...good, 'file': ''},
        },
        'avatar.file',
      ),
      (
        {
          'stickers': [
            {...good, 'animation': 3},
          ],
        },
        'stickers.animation',
      ),
      (
        {
          'stickers': const <Object?>[],
          'avatar': {...good, 'height': 0},
        },
        'avatar.height',
      ),
      ({'stickers': const <Object?>[], 'wallpaper': good}, 'wallpaper.color'),
      (
        {
          'stickers': const <Object?>[],
          'wallpaper': {...good, 'color': 'red'},
        },
        'wallpaper.color',
      ),
    ]) {
      test('is refused, naming $field: ${jsonEncode(json)}', () {
        expect(
          () => codec.decode(jsonEncode(json)),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains(field),
            ),
          ),
        );
      });
    }
  });

  test('changes made at once all stay, also after a restart', () async {
    final storage = FakeKeyValueStore();
    final kept = await KeptEdits.load(storage);
    await [
      kept.update((record) => record.withAvatar(avatar)),
      kept.update((record) => record.withSticker(sticker)),
      kept.update((record) => record.withWallpaper(wallpaper)),
      kept.update((record) => record.withSticker(other)),
    ].wait;

    final again = await KeptEdits.load(storage);
    expect(again.value, kept.value);
    expect(again.value.stickers, [other, sticker]);
    expect(await again.files(), {
      for (final name in ['a.jpg', 'w.jpg', 's.png', 't.png', 't.webm'])
        EditFile(name),
    });

    await again.update((record) => record.withAvatar(null));
    expect((await KeptEdits.load(storage)).value.avatar, isNull);
  });

  test('a record that cannot be read shows nothing, and says of no file that '
      'it is free', () async {
    for (final stored in [
      const StoredValue('{', version: KeptEdits.version),
      const StoredValue('{"stickers":[]}', version: KeptEdits.version + 1),
    ]) {
      final storage = FakeKeyValueStore();
      await storage.write(KeptEdits.namespace, KeptEdits.key, stored);
      final kept = await KeptEdits.load(storage);
      expect(kept.value, const KeptEditsRecord());
      await expectLater(kept.files(), throwsFormatException);
    }
  });

  test('what is made after such a record is kept, and its files are still '
      'not free', () async {
    final storage = FakeKeyValueStore();
    const stored = StoredValue('{"later":1}', version: KeptEdits.version + 1);
    await storage.write(KeptEdits.namespace, KeptEdits.key, stored);
    await (await KeptEdits.load(
      storage,
    )).update((record) => record.withAvatar(avatar));

    final again = await KeptEdits.load(storage);
    expect(again.value.avatar, avatar);
    await expectLater(again.files(), throwsFormatException);
    await again.update((record) => record.withSticker(sticker));
    expect(storage.entries.values, contains(stored), reason: 'as it was');
  });

  test(
    'a store that failed at the start loses nothing to the next change',
    () async {
      final storage = FakeKeyValueStore();
      await (await KeptEdits.load(
        storage,
      )).update((record) => record.withAvatar(avatar));
      storage.failure = Exception('busy');
      final kept = await KeptEdits.load(storage);
      expect(kept.value, const KeptEditsRecord());
      await expectLater(
        kept.update((record) => record.withSticker(sticker)),
        throwsException,
      );
      expect(kept.value, const KeptEditsRecord());

      storage.failure = null;
      await kept.update((record) => record.withSticker(sticker));
      expect(kept.value, KeptEditsRecord(avatar: avatar, stickers: [sticker]));
      expect(await kept.files(), hasLength(2));
    },
  );
}
