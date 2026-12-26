/// Where the files of the tones the user added are, decided by which file the
/// build picks.
library;

export 'tone_files_vm.dart' if (dart.library.js_interop) 'tone_files_js.dart';
