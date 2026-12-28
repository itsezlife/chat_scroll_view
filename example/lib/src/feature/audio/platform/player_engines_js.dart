import 'package:chat_scroll_view_example/src/feature/audio/data/player_backend_on_demand.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_opus/mpx_opus.dart';
import 'package:mpx_player/mpx_player.dart';

/// The page's own player, made with its first engine: the browser's, and the
/// one that decodes Ogg/Opus first where the browser cannot.
PlayerBackends $playerEngines({
  required DeviceLibrary library,
  required SoundArbiter arbiter,
  SoundDeviceLayer? layer,
}) {
  WebPlayerBackend? made;
  WebPlayerBackend page() => made ??= WebPlayerBackend.inBrowser(
    sourcesOf: library.playerSources((_) => const <PlayerSource>[]),
    codec: LibopusCodec(),
  )!;
  return PlayerBackends(
    table: PlayerEngineTable.of(
      defaultTargetPlatform,
      hasOpus: WebPlayerBackend.hasOpus,
    ),
    backends: {
      PlayerEngineKind.element: PlayerBackend$OnDemand(
        arbiter: arbiter,
        make: page,
      ),
      PlayerEngineKind.decodedElement: PlayerBackend$OnDemand(
        arbiter: arbiter,
        make: () => page().decoded,
      ),
    },
  );
}
