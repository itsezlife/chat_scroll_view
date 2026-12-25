import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_controller.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_notification_access.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late NotificationAccessPort$Fake port;
  late NotificationAccessController controller;

  setUp(() {
    port = NotificationAccessPort$Fake();
    controller = NotificationAccessController(port);
    addTearDown(controller.dispose);
  });

  test('nothing is known until the platform is read', () async {
    expect(controller.state.data, isNull);
    expect(controller.state.isMissing, isFalse);
    expect(controller.state.isAskable, isFalse);

    await controller.read();

    expect(controller.state.data, NotificationAccess.askable);
    expect(controller.state.isMissing, isTrue);
    expect(controller.state.isAskable, isTrue);
  });

  test('an ask shows the prompt and takes its answer', () async {
    await controller.read();

    await controller.ask();

    expect(port.requests, 1);
    expect(port.settingsOpened, 0);
    expect(controller.state.data, NotificationAccess.granted);
    expect(controller.state.isMissing, isFalse);
  });

  test('refused, it is still missing', () async {
    port.answer = NotificationAccess.blocked;
    await controller.read();

    await controller.ask();

    expect(controller.state.data, NotificationAccess.blocked);
    expect(controller.state.isAskable, isFalse);
    expect(controller.state.isMissing, isTrue);
  });

  test('once the prompt no longer asks, an ask opens the settings', () async {
    port.state = NotificationAccess.blocked;
    await controller.read();

    await controller.ask();

    expect(port.requests, 0);
    expect(port.settingsOpened, 1);
  });

  test('a burst of asks shows one prompt', () async {
    await controller.read();
    port.prompt = Completer<void>();

    final asks = [for (var i = 0; i < 4; i++) controller.ask()];
    await pumpEventQueue();
    expect(controller.state.isProcessing, isTrue);
    expect(controller.state.isAskable, isTrue, reason: 'as it was meanwhile');
    port.prompt!.complete();
    await Future.wait(asks);

    expect(port.requests, 1);
  });

  test('a call that fails leaves what was known, and may be tried '
      'again', () async {
    await controller.read();
    final failure = StateError('no channel');
    port.failure = failure;

    await controller.ask();

    expect(
      controller.state,
      isA<NotificationAccessState$Failed>().having(
        (state) => state.error,
        'error',
        same(failure),
      ),
    );
    expect(controller.state.data, NotificationAccess.askable);

    port.failure = null;
    await controller.ask();
    expect(controller.state.data, NotificationAccess.granted);
  });

  test('back from the system settings the access is read again', () async {
    port.state = NotificationAccess.blocked;
    controller.followLifecycle();
    await controller.read();

    await controller.openSettings();
    port.state = NotificationAccess.granted;
    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpEventQueue();

    expect(port.settingsOpened, 1);
    expect(controller.state.data, NotificationAccess.granted);
  });
}
