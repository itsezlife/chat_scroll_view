/// What the library asks of a Supabase project, and what it makes of a project
/// that is not ready or answers otherwise than asked.
///
/// **Seam:** `AccountLibrary$Supabase` over the in-memory `BackendServer$Fake`;
/// what every server does alike is `account_library_test.dart`.
library;

import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/account_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/held_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/shipped_packs_seed.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_payloads.dart';
import '../../support/backend_server_fake.dart';
import '../../support/test_library.dart';

const _dogs = [
  TestContent('poodle', pack: 'dogs'),
  TestContent('corgi', pack: 'dogs'),
  TestContent('beagle', pack: 'dogs'),
];
final _pack = TestContent.packOf('dogs', _dogs);

TestLibrary$Supabase _open() =>
    TestLibrary$Supabase(packs: [_pack], content: _dogs);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final unreachable = throwsA(isA<AccountLibraryUnreachable>());

  test('each request is its own function, asked once the session has its '
      'user', () async {
    final rig = _open();
    final AccountLibrary(:installed, :packs, :contents) = rig.library;
    final search = rig.library.search();
    addTearDown(search.dispose);

    await installed.loadPacks();
    await packs.lookup(_pack.id);
    await installed.load(const CollectionId.set('dogs'));
    await installed.loadMore(const CollectionId.set('dogs'));
    await search.search('good');
    await search.loadMore();
    await contents.resolve([_dogs.first.key]);

    expect(
      [for (final (function, _) in rig.server.calls.take(2)) function],
      ['sign_in', 'join_demo'],
    );
    expect(rig.calls.map((call) => call.$1), [
      'get_installed_packs',
      'get_pack',
      'get_pack_contents',
      'get_pack_contents',
      'search_content',
      'search_content',
      'describe_content',
    ]);
    expect(rig.calls.map((call) => call.$2), [
      {'p_limit': 2},
      {'p_pack_id': 'dogs'},
      {'p_pack_id': 'dogs', 'p_limit': 2},
      {'p_pack_id': 'dogs', 'p_limit': 2, 'p_cursor': '1'},
      {'p_query': 'good', 'p_limit': 2},
      {'p_query': 'good', 'p_limit': 2, 'p_cursor': '1'},
      {
        'p_keys': ['document:poodle'],
      },
    ]);
  });

  test(
    'more keys than one call takes go in several, one after another',
    () async {
      final many = [for (var n = 0; n < 250; n++) TestContent('dog-$n')];
      final rig = TestLibrary$Supabase(content: many);
      final found = await rig.library.contents.resolve([
        for (final item in many) item.key,
        many.first.key,
      ]);
      expect(found, hasLength(250));
      expect(
        [
          for (final (_, params) in rig.calls)
            (params['p_keys']! as List).length,
        ],
        [100, 100, 50],
      );
    },
  );

  test('no key asked for is no call', () async {
    final rig = _open();
    expect(await rig.library.contents.resolve(const []), isEmpty);
    expect(rig.server.calls, isEmpty);
  });

  group('a file', () {
    final whole = Uint8List.fromList([for (var n = 0; n < 100; n++) n]);
    final key = _dogs.first.key;
    late TestLibrary$Supabase rig;
    late BackendServer$Fake server;

    setUp(() {
      rig = _open();
      server = rig.server..library.files[_dogs.first.assetPath] = whole;
    });

    Iterable<Map<String, Object?>> downloads() => [
      for (final (function, params) in rig.calls)
        if (function == 'download') params,
    ];

    test('is found once and then read by its ranges; none is asked for past '
        'its end', () async {
      final path = _dogs.first.assetPath;
      expect((await rig.library.file(key, end: 40))?.bytes, hasLength(40));
      expect(
        (await rig.library.file(key, start: 40, end: 1000))?.bytes,
        whole.sublist(40),
      );
      expect((await rig.library.file(key, start: 100))?.bytes, isEmpty);

      expect(rig.calls.map((call) => call.$1), [
        'get_content_file',
        'download',
        'download',
      ]);
      expect(downloads(), [
        {'path': path, 'start': 0, 'end': 40},
        {'path': path, 'start': 40, 'end': 100},
      ]);
    });

    test(
      'from a storage that answers it whole is cut to what was asked',
      () async {
        server.library.servesRanges = false;
        final part = await rig.library.file(key, start: 90, end: 95);
        expect(part?.bytes, whole.sublist(90, 95));
        expect((part?.start, part?.length), (90, 100));
      },
    );

    test(
      'of another length than was told is not taken, and is found anew',
      () async {
        await rig.library.file(key, end: 10);
        server.library.files[_dogs.first.assetPath] = whole.sublist(0, 30);
        await expectLater(rig.library.file(key, start: 10), unreachable);

        final part = await rig.library.file(key, start: 10);
        expect(part?.bytes, whole.sublist(10, 30));
        expect(part?.length, 30);
      },
    );

    test(
      'taken away since it was found is none, and is looked for again',
      () async {
        await rig.library.file(key, end: 10);
        final file = server.library.files.remove(_dogs.first.assetPath)!;
        expect(await rig.library.file(key), isNull);

        server.library.files[_dogs.first.assetPath] = file;
        expect((await rig.library.file(key))?.bytes, whole);
      },
    );

    test('whose bucket is not there, or whose session is refused, is not a '
        'file there is not', () async {
      for (final refusal in ['bucket_not_found', 'unauthorized']) {
        server.refuse['download'] = refusal;
        await expectLater(
          rig.library.file(key),
          throwsA(
            isA<BackendFailure$Refused>().having(
              (e) => e.slug,
              'slug',
              refusal,
            ),
          ),
        );
      }
    });
  });

  test('an answer that is not the function\'s is as good as none', () async {
    final rig = _open();
    rig.server.library.packs = [_pack];
    rig.server.malformed['get_pack'] = {
      ...BackendPayloads.pack(),
      'kind': 'sounds',
    };
    expect(
      await rig.library.packs.lookup(_pack.id),
      isA<PackLookup$Failed>().having(
        (failed) => failed.error,
        'error',
        isA<AccountLibraryUnreachable>(),
      ),
    );
  });

  group('a project without the migration', () {
    test('answers no request, which is not an answer of nothing', () async {
      final rig = _open()..server.library.deployed = false;
      final AccountLibrary(:installed, :packs, :contents) = rig.library;
      await expectLater(installed.loadPacks(), unreachable);
      await expectLater(contents.resolve([_dogs.first.key]), unreachable);
      await expectLater(rig.library.file(_dogs.first.key), unreachable);
      expect(await packs.lookup(_pack.id), isA<PackLookup$Failed>());
      final search = rig.library.search();
      addTearDown(search.dispose);
      await search.search('good');
      expect(search.results.value.contents, isA<CollectionContents$Failed>());
    });

    test('takes no pack from a device that has some, and gives its own once '
        'migrated', () async {
      final rig = _open()..server.library.deployed = false;
      final store = FakeKeyValueStore();
      final held = await HeldContent.load(store)
        ..follow('backend')
        ..keepInstalled(const [PackId('cats')])
        ..keepPack(TestContent.packOf('cats', const [TestContent('manx')]));
      final library = FakeContentLibrary(
        limits: const LibraryLimits(favouriteStickers: 5, savedGifs: 200),
      );
      final reachable = ValueNotifier(true);
      final packs = AccountPacks(
        server: rig.library,
        held: held,
        library: library,
        seed: await ShippedPacksSeed.load(store),
        reachable: reachable,
      );
      addTearDown(() {
        packs.dispose();
        held.dispose();
        library.dispose();
        reachable.dispose();
      });

      await packs.load();
      expect(packs.state.value, isA<AccountPacksState$Failed>());
      expect(held.record.value.installed, const [PackId('cats')]);
      expect(held.record.value.packs, hasLength(1));

      rig.server.library.deployed = true;
      // As the panel opens.
      packs.retryFailed();
      await pumpEventQueue();
      expect(packs.state.value, const AccountPacksState.loaded());
      expect(library.installedPacks(PackKind.stickers).value, [_pack.id]);
    });
  });
}
