import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mpx_transfer/mpx_transfer.dart'
    show TransferEnvelope, TransferNotificationAccess;

/// Android's access, as the transfer envelope asks for it: posting the
/// envelope's notification and the message notices is one permission.
final class NotificationAccessPort$Envelope implements NotificationAccessPort {
  /// The access of [envelope]'s notification.
  const NotificationAccessPort$Envelope(this._envelope);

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

/// Android's access without a transfer envelope: the plugin's own ask.
final class NotificationAccessPort$Android implements NotificationAccessPort {
  /// The access [_plugin] answers.
  const NotificationAccessPort$Android(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<NotificationAccess> access() async =>
      switch (await _android?.areNotificationsEnabled()) {
        true => NotificationAccess.granted,
        _ => NotificationAccess.askable,
      };

  @override
  Future<NotificationAccess> request() async =>
      switch (await _android?.requestNotificationsPermission()) {
        true => NotificationAccess.granted,
        _ => NotificationAccess.blocked,
      };

  @override
  Future<void> openSettings() async {
    await _android?.openAppNotificationSettings();
  }
}

/// iOS and macOS: the system asks once and never again, so whether it
/// asked is kept ([KeyValueStore]); asked and not enabled is blocked.
final class NotificationAccessPort$Apple implements NotificationAccessPort {
  /// The access [_plugin] answers, on macOS or on iOS; whether the system
  /// asked is kept in [_store].
  NotificationAccessPort$Apple(
    this._plugin,
    this._store, {
    required this.macOS,
  });

  final FlutterLocalNotificationsPlugin _plugin;
  final KeyValueStore _store;

  /// Whether the platform is macOS (else iOS).
  final bool macOS;

  static const String _namespace = 'notification_access';
  static const String _askedKey = 'asked';

  Future<bool?> _enabled() async {
    final options = macOS
        ? await _plugin
              .resolvePlatformSpecificImplementation<
                MacOSFlutterLocalNotificationsPlugin
              >()
              ?.checkPermissions()
        : await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.checkPermissions();
    return options?.isEnabled;
  }

  @override
  Future<NotificationAccess> access() async {
    if (await _enabled() ?? false) return NotificationAccess.granted;
    final asked = await _store.read(_namespace, _askedKey);
    return switch (asked) {
      null => NotificationAccess.askable,
      _ => NotificationAccess.blocked,
    };
  }

  @override
  Future<NotificationAccess> request() async {
    await _store.write(
      _namespace,
      _askedKey,
      const StoredValue('1', version: 1),
    );
    final granted = macOS
        ? await _plugin
              .resolvePlatformSpecificImplementation<
                MacOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: true, sound: true)
        : await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: true, sound: true);
    return (granted ?? false)
        ? NotificationAccess.granted
        : NotificationAccess.blocked;
  }

  @override
  Future<void> openSettings() async {
    if (macOS) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >()
          ?.openAppNotificationSettings();
    } else {
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.openAppNotificationSettings();
    }
  }
}
