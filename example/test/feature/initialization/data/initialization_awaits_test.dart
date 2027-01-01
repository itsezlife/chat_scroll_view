/// What each step of the initialization asks of the world outside the app,
/// and which of those answers the first frame waits for.
///
/// **Seam:** `$initializeDependencies` over an `InitializationEnvironment`
/// whose every part notes that it was asked and can hold its answer.
library;

import 'dart:async';
import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/supabase/supabase_project.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/testing.dart';

import '../../../support/backend_server_fake.dart';
import '../../../support/test_dependencies.dart';

/// What a run asked, and the one answer it is kept waiting for.
final class _World {
  /// Holds the answer to [held], if any.
  _World([this.held, this.supabase]);

  final String? held;

  /// The project the run connects to; null for the in-process server.
  final SupabaseProject? supabase;
  final Completer<void> release = Completer<void>();

  /// Each step, with what was asked while it ran, once each, in order.
  final Map<String, List<String>> asked = {};

  String get step => asked.keys.last;

  void enter(String step) => asked[step] = [];

  Future<void> ask(String what) async {
    if (asked.isEmpty) return;
    if (!asked[step]!.contains(what)) asked[step]!.add(what);
    if (what == held) await release.future;
  }

  bool get wasAsked => asked.values.any((asked) => asked.contains(held));

  /// Lets everything go and frees [dependencies], once the work behind the
  /// first frame has let go of the database.
  Future<void> end(Dependencies dependencies) async {
    if (!release.isCompleted) release.complete();
    await Future.wait(dependencies.startedWork.values);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    dependencies.dispose();
    await dependencies.database.close();
  }

  Future<Dependencies> run() => $initializeDependencies(
    environment: testEnvironment(
      config: supabase == null
          ? testConfig
          : const AppConfig(backend: AppBackend.supabase),
      supabase: supabase,
      accountSync: true,
      presence: true,
      storage: _Store(this),
      loader: (key) async {
        await ask('asset ${key.split('/').last}');
        return rootBundle.loadString(key);
      },
      cacheDirectory: (name) async {
        await ask('folder $name');
        return null;
      },
      databaseDirectory: () async {
        await ask('folder of the database');
        // The one part with files: without a folder the database asks the
        // platform for its own.
        final folder = Directory.systemTemp.createTempSync('awaits');
        addTearDown(() => folder.deleteSync(recursive: true));
        return folder.path;
      },
      startLottie:
          ({
            required clock,
            required memoryPressure,
            textures,
            cacheDirectory,
            bytesStore,
          }) async {
            await ask('Lottie');
            return null;
          },
      startVideo: ({required clock, required memoryPressure, textures}) async {
        await ask('video');
        return null;
      },
      startSaver: ({transfers}) {
        unawaited(ask('saver'));
        return FakeMediaSaver(transfers: transfers);
      },
    ),
    beforeStep: enter,
    // Everything started behind the first frame hangs until the release:
    // a run that ends did not wait for it.
    beforeStarted: (work) {
      unawaited(ask('start $work'));
      return release.future;
    },
  );
}

final class _Store implements KeyValueStore {
  _Store(this._world);

  final _World _world;
  final _inner = FakeKeyValueStore();

  @override
  Future<StoredValue?> read(String namespace, String key) async {
    await _world.ask('store $namespace');
    return _inner.read(namespace, key);
  }

  @override
  Future<void> write(String namespace, String key, StoredValue value) =>
      _inner.write(namespace, key, value);

  @override
  Future<void> remove(String namespace, String key) =>
      _inner.remove(namespace, key);
}

/// What each step asks, the steps that ask nothing left out.
const _asked = {
  'Start reading the emoji catalogue': ['asset structure.tsv'],
  'Connect to database': ['folder of the database'],
  'Shrink database': ['start the database shrink'],
  'Migrate app from previous version': ['folder message_cache'],
  'Open the bytes store': ['folder http_bytes'],
  'Load the stores': [
    'store chat_settings',
    'store presence_settings',
    'store chat_list_settings',
    'store app_settings',
    'store message_quick_reaction',
    'store available_reactions',
    'store kept_edits',
    'store held_content',
    'store recents',
    'store library',
    'store preferences',
    'store panel_presentation',
    'store library_seed',
  ],
  'Compose the sound': ['start the cue switches', 'start the cue samples'],
  'Start the media decoders': ['folder media', 'Lottie', 'video'],
  'Place the edits': ['folder of the database'],
  'Connect the backend': [
    'store demo_server',
    'store chat_draft',
    'store demo_sync',
  ],
  'Open the outbox': ['folder transfers'],
  'Open the edits': [
    "start the edits' sweep",
    "start the prepared files' sweep",
    "start the excerpts' sweep",
  ],
  'Sync the account': ['store account_cache', 'start the unsent messages'],
  'Ask for the reactions': ['start the available reactions'],
  'Show the notifications': [
    'start the notifications plugin',
    'start the notification launch',
    'store notification_settings',
  ],
  'Compose the speech': [
    'start the speech settings',
    'start the last heard language',
    'start the speech of the device',
  ],
  'Compose the playback': [
    'start the playback memory',
    'start the spent content',
    'start the view once settings',
    'start the hint counts',
    'start the floating places',
    'start what was opened',
    'start the recordings folder',
  ],
  'Compose the transcripts': ['start the kept transcripts'],
  'Open the asset cache': ['start the device memory read'],
  'Probe the glyphs': ['start the emoji font wait'],
  'Make the panel sources': ["start the account's packs"],
  'Start the saver': ['saver', 'start the saver report'],
  "Load the panel's collections": ["start the panel's collections"],
};

/// The step that waits for each answer; what is not here is not waited for.
const _waits = {
  'folder of the database': 'Connect to database',
  'folder message_cache': 'Migrate app from previous version',
  'folder http_bytes': 'Open the bytes store',
  'store chat_settings': 'Load the stores',
  'store presence_settings': 'Load the stores',
  'store chat_list_settings': 'Load the stores',
  'store app_settings': 'Load the stores',
  'store message_quick_reaction': 'Load the stores',
  'store available_reactions': 'Load the stores',
  'store kept_edits': 'Load the stores',
  'store held_content': 'Load the stores',
  'store recents': 'Load the stores',
  'store library': 'Load the stores',
  'store preferences': 'Load the stores',
  'store panel_presentation': 'Load the stores',
  'store library_seed': 'Load the stores',
  'store demo_server': 'Connect the backend',
  'folder media': 'Start the media decoders',
  'Lottie': 'Start the media decoders',
  'video': 'Start the media decoders',
  'store chat_draft': 'Connect the backend',
  'store demo_sync': 'Connect the backend',
  'folder transfers': 'Open the outbox',
  'store account_cache': 'Sync the account',
  'store notification_settings': 'Show the notifications',
  // Read since the third step, waited for where it is needed.
  'asset structure.tsv': 'Load the emoji catalogue',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Each run has a database file of its own.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  test('each step asks what it needs, in order, and the run waits for none '
      'of the work it only starts', () async {
    final world = _World();
    final dependencies = await world.run();

    final asked = {
      for (final MapEntry(:key, :value) in world.asked.entries)
        if (value.isNotEmpty) key: [...value],
    };
    // Freed before the check: left alive, its lifecycle listeners fail the
    // files that run after this one.
    await world.end(dependencies);

    expect(asked, _asked);
  });

  test('over Supabase nothing of the in-process server is read', () async {
    final world = _World(null, BackendServer$Fake().project);
    final dependencies = await world.run();

    final asked = {for (final asked in world.asked.values) ...asked};
    expect(asked, contains('store backend_session'));
    expect(asked, isNot(contains('store demo_server')));
    expect(asked, isNot(contains('store demo_sync')));
    await world.end(dependencies);
  });

  for (final MapEntry(key: answer, value: step) in _waits.entries) {
    test('"$step" waits for the answer to "$answer"', () async {
      final world = _World(answer);
      var ended = false;
      final run = world.run().whenComplete(() => ended = true);
      while (!world.wasAsked) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      // Long enough for a run that does not wait to go on.
      for (var i = 0; i < 100 && world.step != step; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(world.step, step);
      expect(ended, isFalse);

      world.release.complete();
      await world.end(await run);
    });
  }
}
