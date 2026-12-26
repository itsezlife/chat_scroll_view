/// A whole file as an object of the page, decided by the build: only a page
/// has them, and only a page needs them.
library;

export 'page_objects_vm.dart'
    if (dart.library.js_interop) 'page_objects_js.dart';
