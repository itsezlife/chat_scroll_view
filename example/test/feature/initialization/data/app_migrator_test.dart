import 'dart:io';

import 'package:chat_scroll_view_example/src/common/storage/database.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/app_migrator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Database database;
  var deletions = 0;

  setUp(() async {
    database = Database.memory();
    await database.refresh();
    deletions = 0;
  });
  tearDown(() => database.close());

  Future<AppMigration> migrate(AppVersion version) => AppMigrator.migrate(
    database,
    version: version,
    deleteLegacyStores: () async => deletions++,
  );

  test(
    'the first launch deletes the legacy stores and stores the version',
    () async {
      expect(
        await migrate((major: 1, minor: 0, patch: 0)),
        AppMigration.firstLaunch,
      );

      expect(deletions, 1);
      expect(database.getKey<int>(AppMigrator.versionMajorKey), 1);
      expect(database.getKey<int>(AppMigrator.versionMinorKey), 0);
      expect(database.getKey<int>(AppMigrator.versionPatchKey), 0);
    },
  );

  test('the same version again is up to date and deletes nothing', () async {
    await migrate((major: 1, minor: 0, patch: 0));

    expect(
      await migrate((major: 1, minor: 0, patch: 0)),
      AppMigration.upToDate,
    );
    expect(deletions, 1);
  });

  test('another version migrates and stores it', () async {
    await migrate((major: 1, minor: 0, patch: 0));

    expect(
      await migrate((major: 1, minor: 2, patch: 3)),
      AppMigration.upgraded,
    );
    expect(deletions, 1);
    expect(database.getKey<int>(AppMigrator.versionMinorKey), 2);
    expect(database.getKey<int>(AppMigrator.versionPatchKey), 3);
  });

  test('a failed deletion fails the migration and stores no version, so the '
      'next launch tries again', () async {
    await expectLater(
      AppMigrator.migrate(
        database,
        deleteLegacyStores: () async => throw const FileSystemException('busy'),
      ),
      throwsA(isA<FileSystemException>()),
    );

    expect(database.getKey<int>(AppMigrator.versionMajorKey), isNull);
    expect(await migrate(AppMigrator.current), AppMigration.firstLaunch);
  });

  test('the current version is the pubspec\'s', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version: (\d+)\.(\d+)\.(\d+)',
      multiLine: true,
    ).firstMatch(pubspec)!;

    expect(AppMigrator.current, (
      major: int.parse(match[1]!),
      minor: int.parse(match[2]!),
      patch: int.parse(match[3]!),
    ));
  });
}
