/// The account's packs as the app asks for them: the device's copy at once,
/// the server's answer over it, and what stands while there is none.
///
/// **Seam:** `AccountPacks` over an `AccountLibrary` whose server a test
/// slows, refuses or cuts off, a fake library of the user's packs and the
/// device's stores.
library;

import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/library_sources.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/account_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/held_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/shipped_packs_seed.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_library.dart';

const _dogs = PackId('dogs');
const _cats = PackId('cats');
const _faces = PackId('faces');

final _dogPack = TestContent.packOf('dogs', const [
  TestContent('poodle', pack: 'dogs'),
  TestContent('corgi', pack: 'dogs'),
]);
final _shipped = [
  _dogPack,
  TestContent.packOf('cats', const [TestContent('manx', pack: 'cats')]),
  TestContent.packOf('faces', const [
    TestContent('grin', pack: 'faces', kind: SemanticKind.customEmoji),
  ], kind: PackKind.emoji),
];

/// One launch over what the device keeps.
final class _Launch {
  _Launch._(this.server, this.held, this.library, this.packs, this.link);

  static Future<_Launch> of(
    FakeKeyValueStore store,
    FakeContentLibrary library, {
    List<Pack>? shipped,
    Duration latency = Duration.zero,
  }) async {
    final server = TestLibrary(packs: shipped ?? _shipped)..latency = latency;
    final held = await HeldContent.load(store)
      ..follow('demo');
    final link = ValueNotifier(true);
    final packs = AccountPacks(
      server: server.library,
      held: held,
      library: library,
      seed: await ShippedPacksSeed.load(store),
      reachable: link,
    );
    addTearDown(() {
      packs.dispose();
      held.dispose();
      link.dispose();
    });
    return _Launch._(server, held, library, packs, link);
  }

  final TestLibrary server;
  final HeldContent held;
  final FakeContentLibrary library;
  final AccountPacks packs;
  final ValueNotifier<bool> link;

  List<PackId> installed([PackKind kind = PackKind.stickers]) =>
      library.installedPacks(kind).value;
}

/// [_whole], but for the packs with a failure in [failures].
final class _PartlyAnswering implements AccountLibrary {
  _PartlyAnswering(this._whole, this.failures);

  final AccountLibrary _whole;
  final Map<PackId, Exception> failures;

  @override
  late final PackSource packs = CachingPackSource((id) async {
    if (failures[id] case final failure?) throw failure;
    return _shipped.firstWhere((pack) => pack.id == id);
  });

  @override
  AccountPackList get installed => _whole.installed;

  @override
  ContentResolver get contents => _whole.contents;

  @override
  SearchSource search() => _whole.search();

  @override
  Future<LibraryFilePart?> file(ContentKey key, {int start = 0, int? end}) =>
      _whole.file(key, start: start, end: end);

  @override
  void dispose() => packs.dispose();
}

void main() {
  late FakeKeyValueStore store;
  late FakeContentLibrary library;

  setUp(() {
    store = FakeKeyValueStore();
    library = FakeContentLibrary(
      limits: const LibraryLimits(favouriteStickers: 5, savedGifs: 200),
    );
    addTearDown(library.dispose);
  });

  test('the account\'s packs, every page of them, are installed in the '
      'server\'s order and kept on the device', () async {
    final launch = await _Launch.of(store, library);
    expect(launch.packs.state.value, const AccountPacksState.loading());

    await launch.packs.load();

    expect(launch.packs.state.value, const AccountPacksState.loaded());
    expect(launch.installed(), [_dogs, _cats]);
    expect(launch.installed(PackKind.emoji), [_faces]);
    expect(launch.held.record.value.installed, [_dogs, _cats, _faces]);
    expect(launch.held.record.value.packs[_dogs], _dogPack);
  });

  test('with a server that does not answer yet the next launch has the packs '
      'at once, and takes the answer when it comes', () async {
    await (await _Launch.of(store, library)).packs.load();
    await pumpEventQueue();

    final renamed = Pack(
      id: _dogs,
      kind: PackKind.stickers,
      title: 'Good dogs',
      items: _dogPack.items,
    );
    final launch = await _Launch.of(
      store,
      library,
      shipped: [renamed, ..._shipped.skip(1)],
      latency: const Duration(milliseconds: 20),
    );
    await launch.packs.open();
    expect(
      launch.packs.source.peek(_dogs),
      isA<PackLookup$Found>().having((f) => f.pack.title, 'title', 'dogs'),
    );
    expect(launch.server.asked, 0);

    final load = launch.packs.load();
    expect(launch.packs.source.peek(_dogs), isA<PackLookup$Found>());

    await load;
    expect(
      launch.packs.source.peek(_dogs),
      isA<PackLookup$Found>().having((f) => f.pack.title, 'title', 'Good dogs'),
    );
    expect(launch.held.record.value.packs[_dogs], renamed);
  });

  test('a pack the user has and the device does not hold is not waited for '
      'before the first frame', () async {
    library.apply(const LibraryEdit.installPack(_dogs, PackKind.stickers));
    final launch = await _Launch.of(
      store,
      library,
      latency: const Duration(hours: 1),
    );

    await launch.packs.open();
    expect(launch.packs.source.peek(_dogs), isNot(isA<PackLookup$Found>()));
  });

  test(
    'a server that fails leaves a failed state, asked again by load',
    () async {
      final launch = await _Launch.of(store, library);
      launch.server.failing = true;

      await launch.packs.load();
      expect(launch.packs.state.value, isA<AccountPacksState$Failed>());
      expect(launch.installed(), isEmpty);

      launch.server.failing = false;
      await launch.packs.load();
      expect(launch.packs.state.value, const AccountPacksState.loaded());
      expect(launch.installed(), [_dogs, _cats]);
    },
  );

  test('a server that fails takes nothing the device holds', () async {
    await (await _Launch.of(store, library)).packs.load();
    await pumpEventQueue();

    final launch = await _Launch.of(store, library);
    launch.server.failing = true;
    await launch.packs.open();
    await launch.packs.load();

    expect(launch.packs.source.peek(_dogs), isA<PackLookup$Found>());
    expect(launch.installed(), [_dogs, _cats]);
    expect(launch.held.record.value.installed, [_dogs, _cats, _faces]);
  });

  test('cut off at the launch, the packs come when the link is back', () async {
    final launch = await _Launch.of(store, library);
    launch.server.cut = true;
    launch.link.value = false;
    await launch.packs.load();
    expect(launch.packs.state.value, isA<AccountPacksState$Failed>());

    launch.server.cut = false;
    launch.link.value = true;
    await pumpEventQueue();
    expect(launch.packs.state.value, const AccountPacksState.loaded());
    expect(launch.installed(), [_dogs, _cats]);
  });

  test('packs the server refuses are not asked for as the link comes back; '
      'they are as the panel opens', () async {
    final launch = await _Launch.of(store, library);
    launch.server.failing = true;
    await launch.packs.load();
    expect(launch.packs.state.value, isA<AccountPacksState$Failed>());
    final asked = launch.server.asked;

    launch.link
      ..value = false
      ..value = true;
    await pumpEventQueue();
    expect(launch.server.asked, asked);

    launch.server.failing = false;
    launch.packs.retryFailed();
    await pumpEventQueue();
    expect(launch.packs.state.value, const AccountPacksState.loaded());
  });

  test('a pack not reached is asked for as the link comes back, whatever '
      'another was refused for', () async {
    final server = _PartlyAnswering(TestLibrary(packs: _shipped).library, {
      _dogs: const FormatException('refused'),
      _cats: const AccountLibraryUnreachable(),
    });
    final held = await HeldContent.load(store)
      ..follow('demo');
    final link = ValueNotifier(true);
    final packs = AccountPacks(
      server: server,
      held: held,
      library: library,
      seed: await ShippedPacksSeed.load(store),
      reachable: link,
    );
    addTearDown(() {
      packs.dispose();
      server.packs.dispose();
      held.dispose();
      link.dispose();
    });
    await packs.load();

    server.failures.clear();
    link
      ..value = false
      ..value = true;
    await pumpEventQueue();
    expect(packs.state.value, const AccountPacksState.loaded());
  });

  test('two loads at once ask once', () async {
    final launch = await _Launch.of(store, library);
    await [launch.packs.load(), launch.packs.load()].wait;
    // Two pages of the list and its three packs.
    expect(launch.server.asked, 5);
  });

  test('a pack the user removed is not installed again', () async {
    await (await _Launch.of(store, library)).packs.load();
    library.apply(const LibraryEdit.removePack(_dogs, PackKind.stickers));
    await pumpEventQueue();

    final launch = await _Launch.of(store, library);
    await launch.packs.load();
    expect(launch.installed(), [_cats]);
  });

  test('a pack the server no longer has leaves the device', () async {
    await (await _Launch.of(store, library)).packs.load();
    await pumpEventQueue();

    final launch = await _Launch.of(store, library, shipped: const []);
    await launch.packs.open();
    await launch.packs.load();
    expect(launch.packs.source.peek(_dogs), PackLookup.notFound);
    expect(launch.held.record.value.packs, isEmpty);
  });

  test(
    'disposed while the server has not answered, it installs nothing',
    () async {
      final launch = await _Launch.of(
        store,
        library,
        latency: const Duration(milliseconds: 5),
      );
      final load = launch.packs.load();
      launch.packs.dispose();
      await load;
      expect(launch.installed(), isEmpty);
    },
  );
}
