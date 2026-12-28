import 'dart:io';

import 'package:flutter/services.dart';

const _paths = MethodChannel('chat_scroll_view_example/paths');

// The cache folder the platform side names; null when it does not answer.
Future<String?> _askedCacheDir() async {
  try {
    return await _paths.invokeMethod<String>('cacheDir');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// The VM hook: the folder [name] in the app's cache folder, on Android the
/// one the activity names (`Context.getCacheDir`), on iOS the one the app
/// delegate names (`NSCachesDirectory`), else the app container's
/// `Library/Caches` under its `HOME` (a simulator may set none), elsewhere
/// [$userCacheDirectory]; null where the platform does not say.
/// [operatingSystem] and [environment] default to the running process's.
Future<String?> $appCacheDirectory(
  String name, {
  String? operatingSystem,
  Map<String, String>? environment,
}) async {
  switch (operatingSystem ?? Platform.operatingSystem) {
    case 'android':
      return switch (await _askedCacheDir()) {
        final base? => '$base/$name',
        null => null,
      };
    case 'ios':
      return switch (await _askedCacheDir()) {
        final base? => '$base/$name',
        null => switch ((environment ?? Platform.environment)['HOME']) {
          final home? => '$home/Library/Caches/$name',
          null => null,
        },
      };
    case final os:
      return $userCacheDirectory(
        name,
        operatingSystem: os,
        environment: environment,
      );
  }
}

/// The VM hook: [$appCacheDirectory], made (with its parents) when it is
/// not there. For a folder the platform writes into itself: its encoders
/// and recorders make no folder, and fail on a missing one.
Future<String?> $madeCacheDirectory(
  String name, {
  String? operatingSystem,
  Map<String, String>? environment,
}) async {
  final directory = await $appCacheDirectory(
    name,
    operatingSystem: operatingSystem,
    environment: environment,
  );
  // Synchronous: one small mkdir, and an asynchronous one never completes
  // under a fake clock (a widget test's), which stalled the attach tests.
  if (directory case final made?) Directory(made).createSync(recursive: true);
  return directory;
}

/// The VM hook: the folder [name] for this app in the platform's user cache
/// folder, read from the environment: macOS `~/Library/Caches`, Linux
/// `$XDG_CACHE_HOME` else `~/.cache`, Windows `%LOCALAPPDATA%`; null where
/// there is no known folder (Android and iOS name theirs through the
/// platform, see [$appCacheDirectory]). [operatingSystem] and [environment]
/// default to the running process's.
String? $userCacheDirectory(
  String name, {
  String? operatingSystem,
  Map<String, String>? environment,
}) {
  final env = environment ?? Platform.environment;
  final home = env['HOME'];
  final (base, separator) = switch (operatingSystem ??
      Platform.operatingSystem) {
    'macos' => (home == null ? null : '$home/Library/Caches', '/'),
    'linux' => (
      env['XDG_CACHE_HOME'] ?? (home == null ? null : '$home/.cache'),
      '/',
    ),
    'windows' => (env['LOCALAPPDATA'], r'\'),
    _ => (null, '/'),
  };
  return base == null
      ? null
      : [base, 'chat_scroll_view_example', name].join(separator);
}
