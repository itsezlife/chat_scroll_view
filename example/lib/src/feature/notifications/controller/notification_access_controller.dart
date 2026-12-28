import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_state.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:control/control.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;

/// The notification permission as the app's rows show it: read when made,
/// after each request, and whenever the app comes back to the foreground
/// (the user may have changed it in the system settings).
///
/// One request at a time: [allow] and [openSettings] are dropped while the
/// platform's prompt or its settings are opening. A read never waits for
/// them, nor they for it.
final class NotificationAccessController
    extends StateController<NotificationAccessState>
    with WidgetsBindingObserver {
  /// The permission of [port], read at once.
  NotificationAccessController(NotificationAccessPort port)
    : _port = port,
      super(
        initialState: NotificationAccessState.initial(
          data: const NotificationAccessStateEntity(),
        ),
      ) {
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  final NotificationAccessPort _port;
  final Mutex _requests = Mutex();

  /// Reads the permission again.
  Future<void> refresh() => handle(
    () async => _commit(await _port.access(), 'read'),
    // The access stays as last read.
    error: (error, stackTrace) async => _fail('threw', error),
    name: 'refresh',
  );

  /// Asks for the permission: the platform's prompt while it can still ask,
  /// the system settings once it cannot. Then reads it again. Does nothing
  /// before the first read.
  Future<void> allow() => _request('allow', () async {
    switch (state.data.access) {
      case NotificationAccess.askable:
        await _port.request();
      case _?:
        await _port.openSettings();
      case null:
        return;
    }
    _commit(await _port.access(), 'asked');
  });

  /// Opens the app's notification settings in the system.
  Future<void> openSettings() => _request('openSettings', _port.openSettings);

  Future<void> _request(String name, Future<void> Function() request) async {
    if (_requests.locked) return;
    await _requests.synchronize(
      () => handle(
        () async {
          setState(
            NotificationAccessState.processing(data: state.data, message: name),
          );
          await request();
          setState(
            NotificationAccessState.idle(data: state.data, message: 'done'),
          );
        },
        error: (error, stackTrace) async => _fail('threw', error),
        name: name,
      ),
    );
  }

  // A read keeps the phase: a request may be open over it.
  void _commit(NotificationAccess access, String message) {
    final data = state.data.copyWith(access: access);
    setState(
      state.isProcessing
          ? NotificationAccessState.processing(data: data, message: message)
          : NotificationAccessState.idle(data: data, message: message),
    );
  }

  void _fail(String message, Object error) => setState(
    NotificationAccessState.failed(
      data: state.data,
      message: message,
      error: error,
    ),
  );

  // Back from the system settings: the permission may have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
