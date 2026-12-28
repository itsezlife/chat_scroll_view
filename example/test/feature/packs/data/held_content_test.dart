/// The packs and the pieces of content the device keeps of the account's
/// server: what a screen shows before the server answers.
///
/// **Seam:** `HeldContent` over a `KeyValueStore`, loaded again as the next
/// launch would.
library;

import 'package:chat_scroll_view_example/src/feature/packs/data/held_content.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

const _dogs = PackId('dogs');
const _poodle = ContentDescriptor(
  key: ContentKey.document('poodle'),
  semanticKind: SemanticKind.sticker,
  pack: _dogs,
);
const _wave = ContentDescriptor(
  key: ContentKey.document('wave'),
  semanticKind: SemanticKind.gif,
  size: ContentSize(320, 180),
);

final _pack = Pack(
  id: _dogs,
  kind: PackKind.stickers,
  title: 'Dogs',
  items: const [_poodle],
);

void main() {
  late FakeKeyValueStore store;
  setUp(() => store = FakeKeyValueStore());

  Future<HeldContent> launch({String account = 'ours'}) async {
    final held = await HeldContent.load(store);
    addTearDown(held.dispose);
    return held..follow(account);
  }

  test('what the server answered is there at the next launch: the pack, the '
      'clip of none, and which packs the account has', () async {
    (await launch())
      ..keepPack(_pack)
      ..keepContent([_wave])
      ..keepInstalled([_dogs]);
    await pumpEventQueue();

    final HeldContentRecord(:packs, :installed, :describe) =
        (await launch()).record.value;
    expect(packs, {_dogs: _pack});
    expect(installed, [_dogs]);
    expect(describe(_poodle.key), _poodle);
    expect(describe(_wave.key), _wave);
    expect(describe(const ContentKey.document('other')), isNull);
  });

  test('a record an earlier launch wrote is read as it stands', () async {
    await store.write(
      'held_content',
      'record',
      const StoredValue(
        '{"account":"ours","installed":["dogs"],"packs":[{"id":"dogs",'
        '"kind":"stickers","title":"Dogs","items":[{"key":"document:poodle",'
        '"semanticKind":"sticker","pack":"dogs"}]}],"content":[{"key":'
        '"document:wave","semanticKind":"gif","size":[320,180]}]}',
        version: 1,
      ),
    );
    final record = (await launch()).record.value;
    expect(record.packs, {_dogs: _pack});
    expect(record.installed, [_dogs]);
    expect(record.describe(_wave.key), _wave);
  });

  test('a store too large to decode in place is read the same', () async {
    final many = [
      for (var i = 0; i < HeldContent.maxPacks; i++)
        Pack(
          id: PackId('pack $i'),
          kind: PackKind.stickers,
          title: 'Pack $i',
          items: [
            for (var item = 0; item < 40; item++)
              ContentDescriptor(
                key: ContentKey.document('$i of $item'),
                semanticKind: SemanticKind.sticker,
                pack: PackId('pack $i'),
              ),
          ],
        ),
    ];
    final held = await launch();
    many.forEach(held.keepPack);
    await pumpEventQueue();
    expect(
      (await store.read(HeldContent.namespace, HeldContent.key))!.value.length,
      greaterThan(HeldContent.decodedInPlace),
    );

    expect((await launch()).record.value, held.record.value);
  });

  test('another account\'s content is dropped before it is shown', () async {
    (await launch()).keepPack(_pack);
    await pumpEventQueue();
    expect((await launch(account: 'theirs')).record.value.packs, isEmpty);
    await pumpEventQueue();
    expect((await launch()).record.value.packs, isEmpty);
  });

  for (final (what, value) in const [
    ('no JSON', StoredValue('{', version: 1)),
    ('of another shape', StoredValue('{"packs":3}', version: 1)),
    ('of a later version', StoredValue('{}', version: 9)),
  ]) {
    test('a record that is $what starts empty', () async {
      await store.write('held_content', 'record', value);
      final record = (await launch()).record.value;
      expect(record.packs, isEmpty);
      expect(record.installed, isEmpty);
    });
  }

  test('a pack the server no longer has is forgotten, and what it held with '
      'it', () async {
    final held = await launch()
      ..keepPack(_pack)
      ..forgetPack(_dogs);
    expect(held.record.value.packs, isEmpty);
    expect(held.record.value.describe(_poodle.key), isNull);
  });

  test('the same answer again signals nothing', () async {
    final held = await launch()
      ..keepPack(_pack)
      ..keepContent([_wave])
      ..keepInstalled([_dogs]);
    var signals = 0;
    held.record.addListener(() => signals++);
    held
      ..keepPack(_pack)
      ..keepContent([_wave, _poodle])
      ..keepInstalled([_dogs]);
    expect(signals, 0);
  });

  test('beyond its limits the longest unasked goes first, never a pack the '
      'account has', () async {
    final held = await launch()
      ..keepInstalled([_dogs])
      ..keepPack(_pack);
    for (var i = 0; i < HeldContent.maxPacks + 5; i++) {
      held.keepPack(
        Pack(
          id: PackId('p$i'),
          kind: PackKind.stickers,
          title: '$i',
          items: const [],
        ),
      );
    }
    held.keepContent([
      for (var i = 0; i < HeldContent.maxContent + 5; i++)
        ContentDescriptor(key: ContentKey.document('c$i')),
    ]);
    final record = held.record.value;
    expect(record.packs, hasLength(HeldContent.maxPacks));
    expect(record.packs.keys, contains(_dogs));
    expect(record.packs.keys, isNot(contains(const PackId('p0'))));
    expect(record.describe(const ContentKey.document('c0')), isNull);
    expect(
      record.describe(const ContentKey.document('c${HeldContent.maxContent}')),
      isNotNull,
    );
  });
}
