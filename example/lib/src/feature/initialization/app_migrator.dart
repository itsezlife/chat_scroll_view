import 'package:chat_scroll_view_example/src/common/database/database.dart';
import 'package:l/l.dart';

/// An app version, as the pubspec's `version` names it (the build number
/// left out: a rebuild of one version migrates nothing).
typedef AppVersion = ({int major, int minor, int patch});

/// What [AppMigrator.migrate] found.
enum AppMigration {
  /// No version was stored: the first launch of an app with the app
  /// database, a fresh install or one from before it.
  firstLaunch,

  /// Another version was stored: the app was updated (or downgraded).
  upgraded,

  /// This version was stored: nothing to do.
  upToDate,
}

/// Moves the app's own state from the version that last ran to this one.
///
/// Separate from the database's schema migrations: those move tables, one
/// schema version at a time, whenever the database opens. This moves what
/// the app keeps anywhere (files and folders, stores, preferences) once per
/// app version, keyed by the version it stored in the [IKeyValueStorage]
/// last time.
abstract final class AppMigrator {
  /// The version of this build; the pubspec's `version` (a test holds them
  /// equal).
  static const AppVersion current = (major: 1, minor: 0, patch: 0);

  /// The [IKeyValueStorage] keys of the version stored.
  static const String versionMajorKey = 'app.version.major';

  /// See [versionMajorKey].
  static const String versionMinorKey = 'app.version.minor';

  /// See [versionMajorKey].
  static const String versionPatchKey = 'app.version.patch';

  /// Migrates from the version [storage] holds to [version] and stores
  /// [version]; a failure is logged and rethrown, and the version is not
  /// stored, so the next launch tries again.
  ///
  /// On the first launch [deleteLegacyStores] removes what builds from
  /// before the app database kept apart from it (their standalone message
  /// cache file): it is disposable, and nothing reads it any more.
  static Future<AppMigration> migrate(
    IKeyValueStorage storage, {
    required Future<void> Function() deleteLegacyStores,
    AppVersion version = current,
  }) async {
    final AppMigration migration;
    try {
      final stored = switch ((
        storage.getKey<int>(versionMajorKey),
        storage.getKey<int>(versionMinorKey),
        storage.getKey<int>(versionPatchKey),
      )) {
        (final major?, final minor?, final patch?) => (
          major: major,
          minor: minor,
          patch: patch,
        ),
        _ => null,
      };
      switch (stored) {
        case null:
          l.i('First launch of ${_name(version)} with the app database');
          await deleteLegacyStores();
          migration = AppMigration.firstLaunch;
        case final from when from == version:
          return AppMigration.upToDate;
        case final from:
          l.i('Migrating the app from ${_name(from)} to ${_name(version)}');
          migration = AppMigration.upgraded;
      }
      await storage.setAll({
        versionMajorKey: version.major,
        versionMinorKey: version.minor,
        versionPatchKey: version.patch,
      });
    } on Object catch (error, stackTrace) {
      l.e('The app migration failed: $error', stackTrace);
      rethrow;
    }
    return migration;
  }

  static String _name(AppVersion version) =>
      '${version.major}.${version.minor}.${version.patch}';
}
