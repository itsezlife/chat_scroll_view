/// Opens the device's message cache in a folder, decided by which file the
/// build picks: a SQLite file on native platforms, none on the web yet.
library;

export 'message_cache_file_vm.dart'
    if (dart.library.js_interop) 'message_cache_file_js.dart';
