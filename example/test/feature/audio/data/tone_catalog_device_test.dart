import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_catalog_device.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_ports.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/tone_ports_fake.dart';

final SystemTone _bell = (
  uri: Uri.parse('content://media/internal/audio/media/1'),
  title: 'Bell',
  file: Uri.file('/system/media/audio/Bell.ogg'),
);
final SystemTone _chime = (
  uri: Uri.parse('content://media/internal/audio/media/2'),
  title: 'Chime',
  file: null,
);
final _note = ToneCandidate(
  file: Uri.file('/downloads/note.mp3'),
  name: 'note.mp3',
  bytes: 2048,
  length: const Duration(seconds: 2),
);

void main() {
  late FakeKeyValueStore storage;
  late FakeToneFiles files;
  late FakeSystemTones system;

  setUp(() {
    storage = FakeKeyValueStore();
    files = FakeToneFiles();
    system = FakeSystemTones([_bell, _chime]);
  });

  ToneCatalog$Device open([
    AccountCacheOwner account = AccountCacheOwner.demo,
  ]) {
    final catalog = ToneCatalog$Device(
      rules: ToneRules.android,
      account: account,
      storage: storage,
      files: files,
      system: system,
    );
    addTearDown(catalog.dispose);
    return catalog;
  }

  ToneCatalogContract.run(() {
    final catalog = open();
    return ToneCatalogHarness(
      catalog: catalog,
      ready: ToneCatalog$Device.idOfSystem(_bell),
      pending: ToneCatalog$Device.idOfSystem(_chime),
      accepted: _note,
      refused: (
        ToneCandidate(
          file: Uri.file('/downloads/long.mp3'),
          name: 'long.mp3',
          bytes: 2048,
          length: const Duration(minutes: 2),
        ),
        ToneRefusal.tooLong,
      ),
      bring: (id) async {
        system.asked[_chime.uri]!.complete(Uri.file('/cache/chime.ogg'));
        await pumpEventQueue();
      },
      setFailing: ({required failing}) => files.failure = system.failure =
          failing ? Exception('unreachable') : null,
    );
  });

  group('the added tones', () {
    const mine = AccountCacheOwner('backend:here', user: 1);
    const other = AccountCacheOwner('backend:here', user: 2);

    test(
      'are there after a restart, without the extension in their name',
      () async {
        await open(mine).add(_note);

        final next = open(mine);
        await next.load();

        final tone = next.tones.value.first;
        expect(tone.title, 'note');
        expect(tone.origin, NoticeToneOrigin.account);
        expect(await next.resolve(tone.id), isA<ToneFile$Ready>());
      },
    );

    test(
      "are the account's: another one neither sees nor keeps them",
      () async {
        await open(mine).add(_note);

        final next = open(other);
        await next.load();
        expect(next.tones.value.map((tone) => tone.title), ['Bell', 'Chime']);
        expect(files.kept, isEmpty);

        final back = open(mine);
        await back.load();
        expect(back.tones.value.map((tone) => tone.title), ['Bell', 'Chime']);
      },
    );

    test('hold one file once, however often it is added', () async {
      final catalog = open();
      final added = await (catalog.add(_note), catalog.add(_note)).wait;
      await catalog.load();

      expect(added.$1, added.$2);
      expect(catalog.tones.value.map((tone) => tone.title), [
        'note',
        'Bell',
        'Chime',
      ]);
      expect(files.kept, hasLength(1));
    });
  });

  test('a chosen tone has its file before the list was ever shown', () async {
    final id = ToneCatalog$Device.idOfSystem(_bell);

    expect(await open().resolve(id), ToneFile.ready(_bell.file!));
  });

  test('a file the system did not give is asked for again', () async {
    final catalog = open();
    final id = ToneCatalog$Device.idOfSystem(_chime);
    await catalog.resolve(id);
    system.asked.remove(_chime.uri)!.complete(null);
    await pumpEventQueue();

    expect(await catalog.resolve(id), const ToneFile.pending());
    expect(system.asked, contains(_chime.uri));
  });

  test(
    'a file the system gives at once is there at the first question',
    () async {
      final catalog = open();
      final file = catalog.resolve(ToneCatalog$Device.idOfSystem(_chime));
      await pumpEventQueue();
      system.asked[_chime.uri]!.complete(Uri.file('/cache/chime.ogg'));

      expect(await file, ToneFile.ready(Uri.file('/cache/chime.ogg')));
    },
  );

  test(
    'the system finds its own tones and the added ones, and no other',
    () async {
      final catalog = open();
      expect(
        await catalog.systemUriOf(ToneCatalog$Device.idOfSystem(_bell)),
        _bell.uri,
        reason: 'before the list was ever shown, as a notice may be',
      );

      await catalog.add(_note);
      final uri = await catalog.systemUriOf(ToneCatalog$Device.idOf(_note));
      expect(uri?.scheme, 'content');
      expect(uri?.path, endsWith('.mp3'));

      expect(await catalog.systemUriOf(const NoticeToneId('gone')), isNull);
    },
  );

  test('a system that does not answer has no tone to play', () async {
    system.failure = Exception('unreachable');

    expect(
      await open().systemUriOf(ToneCatalog$Device.idOfSystem(_bell)),
      isNull,
    );
  });
}
