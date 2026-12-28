/// Opens and deletes the app database's storage, decided by which file the
/// build picks: a SQLite file on native platforms, the browser's storage
/// through drift's WebAssembly build on the web.
library;

export 'database_vm.dart' if (dart.library.js_interop) 'database_js.dart';
