import 'package:mpx_transfer/mpx_transfer.dart'
    show TransferEnvelope, TransferNotificationAccess;

/// Whether the app may post notifications.
enum NotificationAccess {
  /// It may: they show.
  granted,

  /// Not granted, and the platform's prompt can still ask
  /// ([NotificationAccessPort.request]).
  askable,

  /// Not granted, and the prompt no longer asks: only the system settings
  /// bring it back ([NotificationAccessPort.openSettings]).
  blocked,

  /// The platform needs no permission (a desktop without one).
  notRequired;

  /// Whether notifications show.
  bool get shows => this == granted || this == notRequired;
}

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

/// Android's access, as the transfer envelope asks for it: posting the
/// envelope's notification and the message notices is one permission.
final class EnvelopeNotificationAccess implements NotificationAccessPort {
  /// The access of [envelope]'s notification.
  const EnvelopeNotificationAccess(this._envelope);

  final TransferEnvelope _envelope;

  @override
  Future<NotificationAccess> access() async =>
      _of(await _envelope.notificationAccess());

  @override
  Future<NotificationAccess> request() async =>
      _of(await _envelope.requestNotificationAccess());

  @override
  Future<void> openSettings() => _envelope.openNotificationSettings();

  static NotificationAccess _of(TransferNotificationAccess access) =>
      switch (access) {
        TransferNotificationAccess.granted => NotificationAccess.granted,
        TransferNotificationAccess.askable => NotificationAccess.askable,
        TransferNotificationAccess.blocked => NotificationAccess.blocked,
        TransferNotificationAccess.notRequired =>
          NotificationAccess.notRequired,
      };
}
