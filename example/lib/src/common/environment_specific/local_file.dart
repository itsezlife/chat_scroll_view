/// Whether a path names a file on the device, and its bytes, decided by which file the
/// build picks.
library;

export 'local_file_vm.dart' if (dart.library.js_interop) 'local_file_js.dart';
