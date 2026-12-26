/// Where the user's recordings are written and what is there, decided by which
/// file the build picks.
library;

export 'recorded_files_vm.dart'
    if (dart.library.js_interop) 'recorded_files_js.dart';
