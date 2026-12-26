import 'package:chat_scroll_view_example/src/feature/audio/data/player_backend_on_demand.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_scroll_view_example/src/feature/media_stack/platform/library_players_vm.dart';
import 'package:flutter/foundation.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart' show RangedBytes;
import 'package:http_bytes_cache/native_reader.dart' show NativeRangedReaders;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_opus/mpx_opus.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/native.dart';

/// The players of this device under [arbiter]: the platform's own, over the
/// process's one backend, and the one that decodes the files itself, which
/// sounds through [layer] where the app has one. Both read what [library]
/// says, a file streamed too. Neither is made before its first engine.
PlayerBackends $playerEngines({
  required DeviceLibrary library,
  required SoundArbiter arbiter,
  SoundDeviceLayer? layer,
}) {
  // Without the native reader nothing here can read a file.
  if (!library.canEditVideos) {
    return const PlayerBackends(table: PlayerEngineTable([]), backends: {});
  }
  // The viewers' pool brings the backend, the reader and the bytes.
  ({
    NativePlayerBackend backend,
    NativeRangedReaders readers,
    RangedBytes ranged,
    PlayerSourcesOf sourcesOf,
  })
  parts() {
    library.editorPlayers;
    return $libraryPlayerParts!;
  }

  return PlayerBackends(
    table: PlayerEngineTable.of(defaultTargetPlatform),
    backends: {
      PlayerEngineKind.system: PlayerBackend$OnDemand(
        arbiter: arbiter,
        make: () => parts().backend,
      ),
      PlayerEngineKind.pcm: PlayerBackend$OnDemand(
        arbiter: arbiter,
        make: () {
          final (backend: _, :readers, :ranged, :sourcesOf) = parts();
          return PcmPlayerBackend(
            files: LibopusCodec(),
            ranged: ranged,
            sourcesOf: sourcesOf,
            arbiter: arbiter,
            readers: readers,
            plainFiles: layer == null ? null : const PlainSoundFiles(),
            layer: layer,
          );
        },
      ),
    },
  );
}
