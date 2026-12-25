/// The platform's message notifications, decided by which file the build
/// picks: the local notifications plugin on a device and a desktop, the
/// browser's `Notification` on the web.
library;

export 'platform_notifications_vm.dart'
    if (dart.library.js_interop) 'platform_notifications_js.dart';
