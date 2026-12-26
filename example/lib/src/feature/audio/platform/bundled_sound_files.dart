/// Where a player reads a file of the app bundle, decided by the build: a
/// copy on the device, or the page's own URL of it.
library;

export 'bundled_sound_files_vm.dart'
    if (dart.library.js_interop) 'bundled_sound_files_js.dart';
