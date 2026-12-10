import 'dart:io';

import 'package:account_cache_drift/account_cache_drift.dart';
import 'package:chat_scroll_view_example/src/common/database/database.dart';
import 'package:chat_scroll_view_example/src/common/database/platform/database.dart';
import 'package:content_model/testing.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('app_database_');
    addTearDown(() => dir.delete(recursive: true));
  });

  // The database in a file of [dir], as a launch opens it.
  Future<Database> open() async {
    final database = Database.connect(
      NativeDatabase(File('${dir.path}/app.sqlite')),
    );
    addTearDown(database.close);
    await database.refresh();
    return database;
  }

  group('the message cache over the app database', () {
    final databases = Expando<Database>();
    MessageCacheContract.run(() {
      final database = Database.memory();
      final cache = DriftMessageCache(database);
      databases[cache] = database;
      return cache;
    }, close: (cache) => databases[cache]!.close());
  });

  group('the account cache\'s sync store over the app database', () {
    final databases = Expando<Database>();
    SyncStoreContract.run(() {
      final database = Database.memory();
      final store = DriftSyncStore(database);
      databases[store] = database;
      return store;
    }, close: (store) => databases[store]!.close());
  });

  group('the key-value values', () {
    test('read back after a reopen, each with its type', () async {
      final first = await open();
      await first.setAll({'s': 'text', 'i': 3, 'd': 0.5, 'b': true});
      await first.close();

      final second = await open();
      expect(second.getAll(), {'s': 'text', 'i': 3, 'd': 0.5, 'b': true});
      expect(second.getKey<int>('i'), 3);
      expect(second.getKey<String>('i'), isNull);
    });

    test('a key that changes type keeps only its new value', () async {
      final first = await open();
      await first.setKey('k', 1);
      await first.setKey('k', 'one');
      await first.close();

      expect((await open()).getAll(), {'k': 'one'});
    });

    test('are read synchronously at once, and removed', () async {
      final database = await open();
      final write = database.setKey('k', 1);
      expect(database.getKey<int>('k'), 1);
      await write;

      await database.removeKey('k');
      await database.setAll({'a': 1, 'b': 2, 'c': 3});
      await database.removeAll({'a'});
      expect(database.getAll(), {'b': 2, 'c': 3});
      await database.removeAll();
      await database.close();

      expect((await open()).getAll(), isEmpty);
    });

    test('are not read before refresh', () {
      final database = Database.memory();
      addTearDown(database.close);

      expect(() => database.getKey<int>('k'), throwsStateError);
    });

    test('refuse a type they cannot store', () async {
      final database = await open();

      expect(() => database.setKey('k', const [1]), throwsArgumentError);
    });
  });

  group('vacuum', () {
    test('runs when due, then waits the interval', () async {
      final database = await open();
      final now = DateTime(2026, 12);

      expect(await database.vacuumIfDue(now: now), isTrue);
      expect(
        await database.vacuumIfDue(now: now.add(const Duration(days: 6))),
        isFalse,
      );
      expect(
        await database.vacuumIfDue(now: now.add(const Duration(days: 7))),
        isTrue,
      );
    });
  });

  test('closes once, however often it is asked', () async {
    final database = await open();

    await Future.wait([database.close(), database.close()]);
    await database.close();
  });

  test('a database newer than this build fails to open', () async {
    final raw = NativeDatabase(File('${dir.path}/app.sqlite'));
    final newer = Database.connect(raw);
    await newer.refresh();
    await newer.customStatement('PRAGMA user_version = 99');
    await newer.close();

    final database = Database.connect(
      NativeDatabase(File('${dir.path}/app.sqlite')),
    );
    addTearDown(database.close);

    await expectLater(database.refresh(), throwsStateError);
  });

  group('the legacy message cache file', () {
    test('is deleted with its journals and its folder', () async {
      final folder = Directory('${dir.path}/message_cache')..createSync();
      for (final name in ['messages.sqlite', 'messages.sqlite-journal']) {
        File('${folder.path}/$name').writeAsStringSync('old');
      }

      await $deleteDatabase(
        'message_cache',
        path: '${folder.path}/messages.sqlite',
      );

      expect(folder.existsSync(), isFalse);
    });

    test('a folder with something else in it stays', () async {
      final folder = Directory('${dir.path}/message_cache')..createSync();
      File('${folder.path}/messages.sqlite').writeAsStringSync('old');
      File('${folder.path}/other').writeAsStringSync('kept');

      await $deleteDatabase(
        'message_cache',
        path: '${folder.path}/messages.sqlite',
      );

      expect(folder.listSync().map((e) => e.uri.pathSegments.last), ['other']);
    });

    test('nothing to delete is not an error', () async {
      await $deleteDatabase('message_cache', path: '${dir.path}/none.sqlite');
      await $deleteDatabase('message_cache');
    });
  });
}
