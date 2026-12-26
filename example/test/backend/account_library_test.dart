/// The packs the server keeps for the account, asked for: the list of the
/// account's own page by page, one pack, a pack's contents, a search, and
/// what bare keys are, a file's bytes; and what each comes to when the answer is late, refused
/// or never sent.
///
/// **Seam:** `AccountLibrary` and `content_model`'s contracts, once a server:
/// `AccountLibrary$Fake` over a `ChatServer$Fake`, `AccountLibrary$Supabase`
/// over the in-memory `BackendServer$Fake`, the requests of each slowed,
/// refused or cut off by the test.
library;

import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport.dart';
import 'package:chat_scroll_view_example/src/backend/library_sources.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_backend_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import '../support/backend_server_fake.dart';
import '../support/test_account.dart';
import '../support/test_library.dart';

const _dogs = [
  TestContent('poodle', pack: 'dogs'),
  TestContent('corgi', pack: 'dogs'),
  TestContent('beagle', pack: 'dogs'),
];
const _cats = [TestContent('manx', pack: 'cats')];
const _loose = TestContent('wave');

final _pack = TestContent.packOf('dogs', _dogs);

/// Each server, made of the packs and the content given.
const Map<
  String,
  TestLibraryRig Function({List<Pack> packs, List<BundledItem> content})
>
_servers = {
  r'AccountLibrary$Fake': TestLibrary.new,
  r'AccountLibrary$Supabase': TestLibrary$Supabase.new,
};

Future<void> _listAll(AccountPackList packs) async {
  while (await packs.loadPacks()) {}
}

final Matcher _refused = throwsA(isNot(isA<AccountLibraryUnreachable>()));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final MapEntry(key: name, value: make) in _servers.entries) {
    group('$name:', () {
      // A server with three packs and a clip of none.
      TestLibraryRig open() => make(
        packs: [
          _pack,
          TestContent.packOf('cats', _cats),
          TestContent.packOf('empty', const []),
        ],
        content: const [..._dogs, ..._cats, _loose],
      );

      PackSourceContract.run(() async {
        final rig = open();
        return PackSourceHarness(
          source: rig.library.packs,
          known: _pack,
          missingId: const PackId('none'),
          failLookups: ({required failing}) => rig.failing = failing,
          fetches: (_) => rig.asked,
        );
      });

      CollectionSourceContract.run(() async {
        final rig = open();
        final packs = rig.library.installed;
        await _listAll(packs);
        return CollectionSourceHarness(
          source: packs,
          pagedId: const CollectionId.set('dogs'),
          missingId: const CollectionId.set('none'),
          failLoads: ({required failing}) => rig.failing = failing,
          failPages: ({required failing}) => rig.failing = failing,
        );
      });

      SearchSourceContract.run(() async {
        final rig = open();
        return SearchSourceHarness(
          source: rig.library.search(),
          query: 'good',
          otherQuery: 'MANX',
          failSearches: ({required failing}) => rig.failing = failing,
          failPages: ({required failing}) => rig.failing = failing,
        );
      });

      ContentResolverContract.run(() async {
        final rig = open();
        return ContentResolverHarness(
          resolver: rig.library.contents,
          known: [_dogs.first.descriptor, _loose.descriptor],
          unknownKey: const ContentKey.document('unheard-of'),
        );
      });

      group('a file', () {
        final sticker = LottieStickerPack.stickers.first;
        TestLibraryRig stickers() => make(content: LottieStickerPack.stickers);

        test('is answered whole', () async {
          final stored = await rootBundle.load(sticker.assetPath);
          final part = await stickers().library.file(sticker.key);
          expect(part?.start, 0);
          expect(part?.length, stored.lengthInBytes);
          expect(part?.bytes, stored.buffer.asUint8List());
        });

        test('is answered by range, cut at its end', () async {
          final AccountLibrary(:file) = stickers().library;
          final whole = (await file(sticker.key))!.bytes;
          final length = whole.length;

          final middle = await file(sticker.key, start: 10, end: 30);
          expect(middle?.bytes, whole.sublist(10, 30));
          expect((middle?.start, middle?.length), (10, length));

          final last = await file(
            sticker.key,
            start: length - 5,
            end: length + 100,
          );
          expect(last?.bytes, whole.sublist(length - 5));

          final past = await file(sticker.key, start: length + 1);
          expect(past?.bytes, isEmpty);
          expect(past?.length, length);
        });

        test(
          'there is none of is none, one the server lost among them',
          () async {
            final rig = open();
            const unknown = ContentKey.document('unheard-of');
            expect(await rig.library.file(unknown), isNull);
            expect(await rig.library.file(_loose.key), isNull);
          },
        );

        test('comes when the server answers, and not when it is cut off '
            'meanwhile; a refusal is one', () async {
          final rig = stickers()..latency = const Duration(milliseconds: 100);
          final unreachable = throwsA(isA<AccountLibraryUnreachable>());
          var came = false;
          final slow = rig.library
              .file(sticker.key)
              .whenComplete(() => came = true);
          await pumpEventQueue();
          expect(came, isFalse);
          expect(await slow, isNotNull);

          final cut = expectLater(rig.library.file(sticker.key), unreachable);
          rig.cut = true;
          await cut;
          await expectLater(rig.library.file(sticker.key), unreachable);

          rig
            ..cut = false
            ..failing = true;
          await expectLater(rig.library.file(sticker.key), _refused);
        });
      });

      test('the list of packs comes a page at a time, in the server\'s order, '
          'each idle, and ends', () async {
        final packs = open().library.installed;
        expect(packs.collections.value, isEmpty);

        expect(await packs.loadPacks(), isTrue);
        expect(
          [for (final pack in packs.collections.value) pack.metadata.title],
          ['dogs', 'cats'],
        );
        expect(await packs.loadPacks(), isFalse);
        expect(await packs.loadPacks(), isFalse);
        expect(
          [for (final pack in packs.collections.value) pack.id],
          const [
            CollectionId.set('dogs'),
            CollectionId.set('cats'),
            CollectionId.set('empty'),
          ],
        );
        expect(
          {for (final pack in packs.collections.value) pack.contents},
          {CollectionContents.idle},
        );
      });

      test('a list asked for twice at once is one request', () async {
        final rig = open();
        final packs = rig.library.installed;
        await Future.wait([packs.loadPacks(), packs.loadPacks()]);
        expect(rig.asked, 1);
        expect(packs.collections.value, hasLength(2));
      });

      test('nothing answers before the server does', () {
        fakeAsync((async) {
          final rig = open()..latency = const Duration(seconds: 1);
          final AccountLibrary(:packs, :installed, :contents) = rig.library;
          final search = rig.library.search();
          var ended = 0;
          for (final asked in [
            packs.lookup(const PackId('dogs')),
            installed.loadPacks(),
            contents.resolve([_loose.key]),
            search.search('manx'),
          ]) {
            asked.whenComplete(() => ended++);
          }
          async.elapse(const Duration(milliseconds: 999));

          expect(ended, 0);
          expect(packs.peek(const PackId('dogs')), PackLookup.loading);
          expect(installed.collections.value, isEmpty);
          expect(search.results.value.contents, CollectionContents.loading);

          async.elapse(const Duration(milliseconds: 1));
          expect(ended, 4);
          expect(packs.peek(const PackId('dogs')), isA<PackLookup$Found>());
          expect(installed.collections.value, hasLength(2));
          expect(
            search.results.value.contents,
            isA<CollectionContents$Loaded>(),
          );
          search.dispose();
        });
      });

      test(
        'with the network cut off every request is unreachable, and answered '
        'once it is back',
        () async {
          final rig = open()..cut = true;
          final AccountLibrary(:packs, :installed, :contents) = rig.library;
          final unreachable = throwsA(isA<AccountLibraryUnreachable>());

          await expectLater(installed.loadPacks(), unreachable);
          await expectLater(contents.resolve([_loose.key]), unreachable);
          expect(
            await packs.lookup(const PackId('dogs')),
            isA<PackLookup$Failed>().having(
              (failed) => failed.error,
              'error',
              isA<AccountLibraryUnreachable>(),
            ),
          );

          rig.cut = false;
          expect(await installed.loadPacks(), isTrue);
          expect(await contents.resolve([_loose.key]), hasLength(1));
          expect(
            await packs.lookup(const PackId('dogs')),
            isA<PackLookup$Found>(),
          );
        },
      );

      test('a refusal is no server not reached: asked again it says the '
          'same', () async {
        final rig = open()..failing = true;
        final AccountLibrary(:packs, :installed, :contents) = rig.library;

        await expectLater(installed.loadPacks(), _refused);
        await expectLater(contents.resolve([_loose.key]), _refused);
        expect(
          await packs.lookup(const PackId('dogs')),
          isA<PackLookup$Failed>().having(
            (failed) => failed.error,
            'error',
            isNot(isA<AccountLibraryUnreachable>()),
          ),
        );
      });

      test('a network cut off while the answer is out loses it', () {
        fakeAsync((async) {
          final rig = open()..latency = const Duration(seconds: 1);
          Object? ended;
          rig.library.installed.loadPacks().then<void>(
            (_) => ended = 'answered',
            onError: (Object error) => ended = error,
          );
          async.flushMicrotasks();
          expect(rig.asked, 1);
          rig.cut = true;
          async.elapse(const Duration(seconds: 1));
          expect(ended, isA<AccountLibraryUnreachable>());
          expect(rig.library.installed.collections.value, isEmpty);
        });
      });
    });
  }

  group('a file of a message', () {
    test('a file of a message is described as a pack\'s is, and no search '
        'finds it', () async {
      const photo = TestContent('dog-photo');
      final rig = TestLibrary(
        packs: [_pack],
        content: _dogs,
        files: const [photo],
      );
      expect(await rig.library.contents.resolve([photo.key]), {
        photo.key: photo.descriptor,
      });
      final search = rig.library.search();
      addTearDown(search.dispose);
      await search.search('dog-photo');
      expect(
        search.results.value.contents,
        isA<CollectionContents$Loaded>().having(
          (loaded) => loaded.items,
          'items',
          isEmpty,
        ),
      );
    });

    test('is answered as one of a pack is', () async {
      const photo = BundledPhotos.pebble;
      final rig = TestLibrary(files: BundledPhotos.all);
      final stored = await rootBundle.load(photo.assetPath);
      final part = await rig.library.file(photo.key);
      expect(part?.length, stored.lengthInBytes);
      expect(part?.bytes, stored.buffer.asUint8List());
    });
  });

  test('each question about the packs is a request of its own, refused by '
      'its own code', () async {
    final server = ChatServer$Fake(
      seed: AccountSeed(self: TestAccount.me, packs: [_pack]),
    );
    final library = AccountLibrary$Fake(server);
    addTearDown(() {
      library.dispose();
      server.dispose();
    });
    server.requests.refusals[ChatServerRequest.installedPacks] = 'not_now';

    await expectLater(
      library.installed.loadPacks(),
      throwsA(
        isA<ChatServerRefused>().having((e) => e.code, 'code', 'not_now'),
      ),
    );
    expect(await library.packs.lookup(_pack.id), isA<PackLookup$Found>());

    server.requests.refusals.clear();
    expect(await library.installed.loadPacks(), isFalse);
    expect(library.installed.collections.value, hasLength(1));
  });

  test('a Supabase project with no packs answers so, asked by the backend the '
      'app opens', () async {
    final server = BackendServer$Fake();
    final monitor = ConnectionMonitor();
    final backend = AccountBackend$Supabase(
      server.project,
      monitor: monitor,
      store: FakeKeyValueStore(),
      uploads: UploadTransport$Fake(ChatServerRequests()),
      describe: (_) => null,
    );
    addTearDown(() {
      backend.dispose();
      monitor.dispose();
    });

    expect(await backend.library.installed.loadPacks(), isFalse);
    expect(backend.library.installed.collections.value, isEmpty);
    expect(
      await backend.library.packs.lookup(const PackId('dogs')),
      PackLookup.notFound,
    );
    expect(await backend.reactions.available(), AvailableReactions.none);
    expect(
      [for (final (name, _) in server.calls) name],
      [
        'sign_in',
        'join_demo',
        'get_installed_packs',
        'get_pack',
        'get_available_reactions',
      ],
    );
  });
}
