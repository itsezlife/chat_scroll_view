import 'package:content_model/content_model.dart' show ContentKey;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_player/mpx_player.dart';

/// The web hook: no players.
bool get $hasLibraryPlayers => false;

/// The web hook: no device library, so no players.
PlayerPool? $libraryPlayers(
  MediaLibrary? library, {
  required Future<String?> Function(ContentKey key) fileOf,
  IBytesStore? captures,
  PlayerSourcesOf Function(PlayerSourcesOf sourcesOf)? route,
}) => null;

/// The web hook: nothing was made.
void $disposeLibraryPlayers() {}
