import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/media_stack/data/capture_media.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:http_bytes_cache/native_reader.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey, SoundArbiter;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/native.dart';
import 'package:mpx_ui/mpx_ui.dart';

_LibraryPlayers? _$made;

/// Whether [$libraryPlayers] can make players here.
bool get $hasLibraryPlayers => NativeRangedReaders.isAvailable;

/// The platform's players for [library]'s videos (null has none), the
/// camera's and the chat's: a library key plays its file in place
/// (`LibraryPlayerSources.of`), a capture's local key its ranged resource
/// among [ranged] (whole in the bytes store, read natively), a chat clip what
/// [clipsOf] says of it, its missing parts fetched through [ranged]; every
/// other key has no source. [route] wraps that answer for keys a host aliases
/// (an outgoing item's key plays as its source). They sound as [arbiter], the
/// app's one, says; without it as one of their own. Null where
/// the native reader the backend is built over is not built. One per
/// process (the native reader and the backend's channels are).
PlayerPool? $libraryPlayers(
  MediaLibrary? library, {
  RangedBytes? ranged,
  List<PlayerSource> Function(MediaKey key)? clipsOf,
  SoundArbiter? arbiter,
  PlayerSourcesOf Function(PlayerSourcesOf sourcesOf)? route,
}) {
  if (_$made case final made?) return made.pool;
  if (!NativeRangedReaders.isAvailable) return null;
  // With none given only library videos play: local sources, which the
  // platform player reads itself.
  final own = switch (ranged) {
    _? => null,
    null => _OwnRanged(),
  };
  final readers = NativeRangedReaders(ranged ?? own!.ranged);
  FutureOr<List<PlayerSource>> sourcesOf(MediaKey key) {
    if (library != null && LibraryFetcher.handles(key)) {
      return LibraryPlayerSources.of(library, key);
    }
    final captured = CaptureMedia.playerSourcesOf(key);
    return captured.isNotEmpty ? captured : clipsOf?.call(key) ?? const [];
  }

  final backend = NativePlayerBackend(
    readers: readers,
    sourcesOf: route?.call(sourcesOf) ?? sourcesOf,
  );
  final made = _$made = _LibraryPlayers(
    pool: PlayerPool(backend: backend, arbiter: arbiter),
    backend: backend,
    readers: readers,
    own: own,
  );
  return made.pool;
}

/// Releases what [$libraryPlayers] made, in reverse; completes once nothing
/// reads through it.
Future<void> $disposeLibraryPlayers() async {
  final made = _$made;
  _$made = null;
  if (made == null) return;
  made.pool.dispose();
  made.backend.dispose();
  await made.readers.close();
  await made.own?.close();
}

final class _LibraryPlayers {
  _LibraryPlayers({
    required this.pool,
    required this.backend,
    required this.readers,
    required this.own,
  });

  final PlayerPool pool;
  final NativePlayerBackend backend;
  final NativeRangedReaders readers;
  // Made where no ranged resources were given.
  final _OwnRanged? own;
}

/// Ranged resources of nothing, for a reader that needs some.
final class _OwnRanged {
  final MemoryBytesCache _store = MemoryBytesCache();
  final HttpBytesClient _client = HttpBytesClient();

  late final RangedBytes ranged = RangedBytes(store: _store, client: _client);

  Future<void> close() async {
    await ranged.close();
    await _client.close();
    await _store.close();
  }
}
