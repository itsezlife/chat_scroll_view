/// What the app knows of a piece of content by its key.
///
/// **Seam:** `KnownContent` over an account's server a test holds or cuts
/// off, asked by key and through the resolver and fetcher the asset pipeline
/// takes.
library;

import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/held_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_library.dart';

const _heart = TestContent(
  'heart',
  pack: 'faces',
  kind: SemanticKind.customEmoji,
  emoji: '\u2764\uFE0F',
);
const _wave = TestContent('wave', kind: SemanticKind.gif);
const _first = TestContent('first', pack: 'dogs', emoji: 'x');
const _last = TestContent('last', pack: 'dogs');
final _faces = TestContent.packOf('faces', const [
  _heart,
], kind: PackKind.emoji);
final _dogs = TestContent.packOf('dogs', const [_first, _last]);

void main() {
  late TestLibrary server;
  late HeldContent held;
  late ValueNotifier<bool> link;

  setUp(() async {
    server = TestLibrary(
      packs: [_faces, _dogs],
      content: const [_heart, _wave, _first, _last],
    );
    held = await HeldContent.load(FakeKeyValueStore());
    link = ValueNotifier(true);
    addTearDown(() {
      held.dispose();
      link.dispose();
    });
  });

  KnownContent open() {
    final known = KnownContent(held: held)
      ..follow(server.library, account: 'demo', reachable: link);
    addTearDown(known.dispose);
    return known;
  }

  test('a file of the build is known from the start', () {
    const photo = BundledPhotos.harbour;
    final known = KnownContent(held: held, items: const [photo]);
    addTearDown(known.dispose);

    expect(known.describe(photo.key)?.byteSize, photo.byteSize);
    expect(
      known.descriptors.map((descriptor) => descriptor.key),
      contains(photo.key),
    );
  });

  test(
    'a file is asked of the server followed, and of none is not reached',
    () {
      expect(
        KnownContent(held: held).file(_wave.key),
        throwsA(isA<AccountLibraryUnreachable>()),
      );
      server.cut = true;
      expect(open().file(_wave.key), throwsA(isA<AccountLibraryUnreachable>()));
    },
  );

  test('what the device holds is known without the server', () async {
    held
      ..follow('demo')
      ..keepPack(_faces);
    server.cut = true;
    final known = open();
    expect(known.describe(_heart.key), _heart.descriptor);
    expect(await known.resolve([_heart.key]), {_heart.key: _heart.descriptor});
    expect(server.asked, 0);
  });

  test('a key nothing here knows is asked for once, told and kept', () async {
    final known = open();
    var told = 0;
    known.changes.addListener(() => told++);
    expect(known.describe(_wave.key), isNull);

    expect(await known.resolve([_wave.key]), {_wave.key: _wave.descriptor});
    expect(told, 1);
    expect(known.describe(_wave.key), _wave.descriptor);
    await known.resolve([_wave.key]);
    expect(server.asked, 1);
  });

  test('one the server does not have is left out', () async {
    expect(await open().resolve([const ContentKey.document('other')]), isEmpty);
  });

  test('a server that is late or fails fails the ask, and what was asked is '
      'told once the server is reached', () async {
    final known = open();
    server.cut = true;
    link.value = false;
    await expectLater(
      known.resolve([_wave.key]),
      throwsA(isA<AccountLibraryUnreachable>()),
    );

    server.cut = false;
    link.value = true;
    await pumpEventQueue();
    expect(known.describe(_wave.key), _wave.descriptor);
  });

  test('what the server refused to say is not asked for as it is reached '
      'again', () async {
    final known = open();
    server.failing = true;
    await expectLater(known.resolve([_wave.key]), throwsException);
    final asked = server.asked;

    link
      ..value = false
      ..value = true;
    await pumpEventQueue();
    expect(server.asked, asked);
  });

  test('an emoji reads as itself, a custom one as the emoji it stands for, a '
      'sticker as nothing', () {
    held
      ..follow('demo')
      ..keepPack(_faces)
      ..keepPack(_dogs);
    final known = open();
    expect(known.textOf(const ContentKey.unicode('\u{1F600}')), '\u{1F600}');
    expect(known.textOf(_heart.key), '\u2764\uFE0F');
    expect(known.textOf(_first.key), isNull);
    expect(known.textOf(const ContentKey.document('other')), isNull);
  });

  test('an emoji plays as the custom emoji of the account\'s packs that '
      'stands for it, its presentation left aside', () {
    held
      ..follow('demo')
      ..keepPack(_faces);
    final known = open();
    const plain = ContentKey.unicode('\u2764');
    // A pack merely looked at gives no emoji its art.
    expect(known.animatedOf(plain), isNull);

    held.keepInstalled([_faces.id]);
    expect(known.animatedOf(plain), _heart.key);
    expect(
      known.animatedOf(const ContentKey.unicode('\u2764\uFE0F')),
      _heart.key,
    );
    expect(known.animatedOf(const ContentKey.unicode('\u{1F600}')), isNull);
    expect(known.animatedOf(_heart.key), isNull);
  });

  test('the notices take the ends of the account\'s first sticker pack, and '
      'nothing while there is none', () {
    final known = open();
    expect(known.noticeStickers, isNull);
    held
      ..keepPack(_faces)
      ..keepPack(_dogs)
      ..keepInstalled([_faces.id, _dogs.id]);
    expect(known.noticeStickers, (empty: _last.key, notFound: _first.key));
  });
}
