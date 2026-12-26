/// How the demo reads an asset's bytes, decided by which file the build picks.
library;

export 'asset_bytes_vm.dart' if (dart.library.js_interop) 'asset_bytes_js.dart';
