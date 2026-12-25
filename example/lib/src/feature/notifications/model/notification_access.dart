/// Whether the app may post notifications.
enum NotificationAccess {
  /// It may: they show.
  granted,

  /// Not granted, and the platform's prompt can still ask
  /// (`NotificationAccessPort.request`).
  askable,

  /// Not granted, and the prompt no longer asks: only the system settings
  /// bring it back (`NotificationAccessPort.openSettings`).
  blocked,

  /// The platform needs no permission (a desktop without one).
  notRequired;

  /// Whether notifications show.
  bool get shows => this == granted || this == notRequired;
}
