/// What a failed start shows, and that a good one runs the app over its
/// dependencies.
library;

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/widget/app_error.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_dependencies.dart';

void main() {
  testWidgets('a failed start names its step and runs nothing', (tester) async {
    final ran = <Widget>[];

    await tester.runAsync(
      () => expectLater(
        $initializeApp(
          environment: testEnvironment(
            loader: (key) async => throw StateError('no catalogue'),
          ),
          run: ran.add,
        ),
        throwsA(
          isA<InitializationStepError>()
              .having((error) => error.step, 'step', 'Load the emoji catalogue')
              .having((error) => error.error, 'error', isStateError),
        ),
      ),
    );

    expect(ran, isEmpty);
  });

  testWidgets('the failure screen says the app could not start, and why', (
    tester,
  ) async {
    await tester.pumpWidget(AppError(error: StateError('no catalogue')));

    expect(find.text('The app could not start'), findsOneWidget);
    expect(find.textContaining('no catalogue'), findsOneWidget);
  });

  testWidgets('a good start runs the app over the dependencies it made', (
    tester,
  ) async {
    final ran = <Widget>[];
    Dependencies? made;

    await tester.runAsync(
      () => $initializeApp(
        environment: testEnvironment(
          config: const AppConfig(startAt: StartDestination.chat),
        ),
        run: ran.add,
        onSuccess: (dependencies) => made = dependencies,
      ),
    );
    final injected = ran.single as InheritedDependencies;
    addTearDown(injected.dependencies.dispose);

    expect(
      injected.child,
      isA<ChatDemoApp>().having(
        (app) => app.start,
        'the page the config names',
        StartDestination.chat,
      ),
    );
    // The first frame goes once the app is in the tree.
    expect(tester.binding.sendFramesToEngine, isFalse);
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(tester.binding.sendFramesToEngine, isTrue);
    expect(made, same(injected.dependencies));
  });

  test('the app opens the messages its config names, and the backend\'s '
      'chats over the backend', () {
    ChatDemoApp app(AppConfig config) => ChatDemoApp.configured(config);

    for (final messages in BundledMessages.values) {
      final made = app(AppConfig(bundledMessages: messages));
      // The comments are the screen's own source; the showcase is read from
      // the app's dependencies.
      expect(
        made.chatDataSourceLoader ?? made.chatDataSourceFor,
        messages == BundledMessages.comments ? isNull : isNotNull,
        reason: '$messages',
      );
    }
    final backend = app(const AppConfig(backend: AppBackend.supabase));
    expect(backend.chatDataSourceLoader, isNull);
    expect(backend.chatDataSourceFor, isNotNull);
  });
}
