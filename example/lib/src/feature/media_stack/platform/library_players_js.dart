import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx_core/mpx_core.dart' show SoundArbiter;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_player/mpx_player.dart';

/// The web hook: no players.
bool get $hasLibraryPlayers => false;

/// The web hook: no device library, so no players.
PlayerPool? $libraryPlayers(
  MediaLibrary? library, {
  IBytesStore? captures,
  SoundArbiter? arbiter,
  PlayerSourcesOf Function(PlayerSourcesOf sourcesOf)? route,
}) => null;

/// The web hook: nothing was made.
void $disposeLibraryPlayers() {}
