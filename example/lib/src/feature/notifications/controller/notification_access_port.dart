import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';

/// The one permission the app's notifications need, as a platform asks
/// for it: the message notices and, on Android, the transfer envelope's
/// progress (the same permission there, so one prompt covers both).
abstract interface class NotificationAccessPort {
  /// The access now.
  Future<NotificationAccess> access();

  /// Shows the platform's prompt and answers the access after it.
  Future<NotificationAccess> request();

  /// Opens the app's notification settings in the system.
  Future<void> openSettings();
}
