/// The real chat screen as a perf subject: `ChatDemoApp` through
/// `chatDataSourceLoader`, production bubbles and widgets, on generated
/// messages (no backend, no network).
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'perf_host.dart';

/// A mounted real chat screen over [history] generated messages.
final class RealChatHost implements PerfHost {
  RealChatHost._(this.tester, this._services, this.history);

  /// Mounts the screen from clean storage and waits for the first messages.
  static Future<RealChatHost> mount(
    WidgetTester tester,
    int history, {
    SoftKeyboardPort? softKeyboard,
  }) async {
    final dependencies = await $initializeDependencies(
      // The platform's parts, everything in memory, and the process left as
      // the test binding set it up.
      environment: InitializationEnvironment(
        // The build's defines, so a suite measures the arm it was built as.
        config: AppConfig.fromEnvironment(),
        ownsProcess: false,
        cacheDirectory: null,
        glyphCache: () => (cache: null, artVersion: null),
        keyValueStore: FakeKeyValueStore(),
      ),
    );
    await tester.pumpWidget(
      dependencies.inject(
        ChatDemoApp(
          softKeyboard: softKeyboard ?? const PlatformSoftKeyboard(),
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () async => GeneratedChatDataSource(messageCount: history),
          ),
        ),
      ),
    );
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (find.byType(MessageBubble).evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        fail('chat screen showed no message within 30 s');
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    return RealChatHost._(tester, dependencies, history);
  }

  @override
  final WidgetTester tester;
  final Dependencies _services;

  @override
  final int history;

  @override
  Finder get viewport => find.byType(ChatScrollView);

  @override
  ChatScrollController get controller =>
      tester.widget<ChatScrollView>(viewport).controller;

  /// The pad the host reserves under the viewport, in logical pixels.
  ValueListenable<double> get pad =>
      tester.widget<ChatScrollView>(viewport).bottomPadding!;

  @override
  Future<void> dispose() async {
    await tester.pumpWidget(const SizedBox.shrink());
    _services.dispose();
    await tester.pump(const Duration(milliseconds: 500));
  }
}
