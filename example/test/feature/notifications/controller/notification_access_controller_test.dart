/// The notification permission as the app's rows show it: read, asked for,
/// refused, a platform that throws, a burst of taps, and the app's return
/// from the system settings.
///
/// **Seam:** `NotificationAccessController` over `NotificationAccessPort`.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_controller.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_state.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Its prompt stays up until [answer].
final class _Port implements NotificationAccessPort {
  NotificationAccess state = NotificationAccess.askable;
  int settingsOpened = 0;
  Error? settingsError;
  final List<Completer<void>> prompts = [];

  void answer(NotificationAccess access) {
    state = access;
    prompts.last.complete();
  }

  @override
  Future<NotificationAccess> access() async => state;

  @override
  Future<NotificationAccess> request() async {
    prompts.add(Completer());
    await prompts.last.future;
    return state;
  }

  @override
  Future<void> openSettings() async {
    settingsOpened++;
    if (settingsError case final error?) throw error;
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late _Port port;
  late NotificationAccessController controller;

  Future<void> make(NotificationAccess access) async {
    port = _Port()..state = access;
    controller = NotificationAccessController(port);
    addTearDown(controller.dispose);
    expect(controller.state.data.access, isNull);
    await pumpEventQueue();
    expect(controller.state.data.access, access);
  }

  test('asked while it can be: granted, it shows', () async {
    await make(NotificationAccess.askable);
    final asked = controller.allow();
    await pumpEventQueue();
    expect(controller.state, isA<NotificationAccessState$Processing>());
    port.answer(NotificationAccess.granted);
    await asked;
    expect(controller.state, isA<NotificationAccessState$Idle>());
    expect(controller.state.data.access, NotificationAccess.granted);
    expect(port.settingsOpened, 0);
  });

  test('refused for good, the next ask opens the system settings', () async {
    await make(NotificationAccess.askable);
    final asked = controller.allow();
    await pumpEventQueue();
    port.answer(NotificationAccess.blocked);
    await asked;
    expect(controller.state.data.access, NotificationAccess.blocked);

    await controller.allow();
    expect(port.prompts, hasLength(1));
    expect(port.settingsOpened, 1);
  });

  test('settings the platform cannot open fail with its error, the access '
      'as last read', () async {
    await make(NotificationAccess.blocked);
    final error = StateError('no settings');
    port.settingsError = error;
    await controller.openSettings();
    expect(
      controller.state,
      isA<NotificationAccessState$Failed>().having(
        (s) => s.error,
        'error',
        same(error),
      ),
    );
    expect(controller.state.data.access, NotificationAccess.blocked);

    port.settingsError = null;
    await controller.openSettings();
    expect(controller.state, isA<NotificationAccessState$Idle>());
    expect(port.settingsOpened, 2);
  });

  test('a burst asks once, and opens nothing beside the prompt', () async {
    await make(NotificationAccess.askable);
    final asked = controller.allow();
    await controller.allow();
    await controller.openSettings();
    await pumpEventQueue();
    expect(port.prompts, hasLength(1));
    expect(port.settingsOpened, 0);
    port.answer(NotificationAccess.granted);
    await asked;
  });

  test('read again when the app comes back, and not once disposed', () async {
    await make(NotificationAccess.blocked);
    port.state = NotificationAccess.granted;
    controller.didChangeAppLifecycleState(AppLifecycleState.inactive);
    await pumpEventQueue();
    expect(controller.state.data.access, NotificationAccess.blocked);
    controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(controller.state.data.access, NotificationAccess.granted);

    final own = NotificationAccessController(port)..dispose();
    expect(binding.removeObserver(own), isFalse);
  });
}
