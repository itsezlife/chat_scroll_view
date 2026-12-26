/// The players of the chat's voices, music and round videos, decided by which
/// file the build picks: the native ones are not importable in a web build.
library;

export 'player_engines_vm.dart'
    if (dart.library.js_interop) 'player_engines_js.dart';
