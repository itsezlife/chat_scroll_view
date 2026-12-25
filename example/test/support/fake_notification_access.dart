import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';

/// A platform's notification permission, answered by the test.
final class NotificationAccessPort$Fake implements NotificationAccessPort {
  /// Whether the notifications show now.
  NotificationAccess state = NotificationAccess.askable;

  /// What the user answers the platform's prompt with.
  NotificationAccess answer = NotificationAccess.granted;

  /// Holds the prompt open until completed; null answers at once.
  Completer<void>? prompt;

  /// The times the prompt was shown.
  int requests = 0;

  /// The times the system settings were opened.
  int settingsOpened = 0;

  @override
  Future<NotificationAccess> access() async => state;

  @override
  Future<NotificationAccess> request() async {
    requests++;
    await prompt?.future;
    return state = answer;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}
