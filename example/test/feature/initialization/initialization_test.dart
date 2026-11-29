/// What a failed start shows, and that a good one runs the app over its
/// dependencies.
library;

import 'package:chat_scroll_view_example/src/app/app_services.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_demo_app.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/app_error.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/initialization.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/initialize_dependencies.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_services.dart';

void main() {
  testWidgets('a failed start names its step and runs nothing', (tester) async {
    final ran = <Widget>[];

    await expectLater(
      $initializeApp(
        environment: InitializationEnvironment(
          ownsProcess: false,
          createServices: ({journal}) async => throw StateError('no catalogue'),
        ),
        run: ran.add,
      ),
      throwsA(
        isA<InitializationStepError>()
            .having((error) => error.step, 'step', 'Create the app services')
            .having((error) => error.error, 'error', isStateError),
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
    final services = (await tester.runAsync(createTestServices))!;
    addTearDown(services.dispose);
    final ran = <Widget>[];

    await tester.runAsync(
      () => $initializeApp(
        environment: InitializationEnvironment(
          ownsProcess: false,
          createServices: ({journal}) async => services,
        ),
        run: ran.add,
      ),
    );

    final injected = ran.single as InheritedDependencies;
    expect(injected.dependencies.services, same(services));
    expect(
      injected.child,
      isA<ChatDemoApp>().having(
        (app) => app.services,
        'services',
        same(services),
      ),
    );
  });

  test('a run that does not own the process runs only the app\'s steps, '
      'in order, each timed', () async {
    final services = await createTestServices();
    addTearDown(services.dispose);

    final dependencies = await $initializeDependencies(
      environment: InitializationEnvironment(
        ownsProcess: false,
        createServices: ({journal}) async {
          expect(journal, isNull, reason: 'the services keep their own');
          return services;
        },
      ),
    );

    expect(
      [for (final step in dependencies.initializationMetrics.steps) step.name],
      [
        'Open the diagnostics journal',
        'Connect the backend',
        'Create the app services',
      ],
    );
    expect(dependencies.services, isA<AppServices>());
  });
}
