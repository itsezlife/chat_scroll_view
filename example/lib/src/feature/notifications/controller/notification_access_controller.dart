import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access_state.dart';
import 'package:control/control.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

/// The notification permission as a screen shows it and asks for it.
///
/// One call at a time: taps while the platform's prompt is up do nothing,
/// and a read then is not needed, as an ask reads the access after it.
final class NotificationAccessController
    extends StateController<NotificationAccessState>
    with DroppableControllerHandler {
  /// The permission of [port]; nothing is known until [read].
  NotificationAccessController(NotificationAccessPort port)
    : _port = port,
      super(initialState: NotificationAccessState.initial());

  final NotificationAccessPort _port;
  AppLifecycleListener? _$lifecycle;

  /// Reads the access again each time the app comes back: the user may have
  /// changed it in the system settings.
  void followLifecycle() =>
      _$lifecycle ??= AppLifecycleListener(onResume: () => unawaited(read()));

  /// Reads the access.
  Future<void> read() => _run('read', () async {});

  /// Asks for the permission: the platform's prompt while it can ask, else
  /// the system settings.
  Future<void> ask() => _run('ask', () async {
    if (state.data == NotificationAccess.askable) {
      await _port.request();
    } else {
      await _port.openSettings();
    }
  });

  /// Opens the app's notification settings in the system.
  Future<void> openSettings() => _run('open settings', _port.openSettings);

  // [action], then the access after it.
  Future<void> _run(String name, Future<void> Function() action) => handle(
    () async {
      setState(
        NotificationAccessState.processing(
          data: state.data,
          message: 'Notification access: $name',
        ),
      );
      await action();
      final access = await _port.access();
      setState(
        NotificationAccessState.idle(
          data: access,
          message: 'Notification access is ${access.name}',
        ),
      );
    },
    error: (error, stackTrace) async => setState(
      NotificationAccessState.failed(
        data: state.data,
        message: 'Notification access failed to $name',
        error: error,
      ),
    ),
    name: name,
  );

  @override
  void dispose() {
    _$lifecycle?.dispose();
    super.dispose();
  }
}
