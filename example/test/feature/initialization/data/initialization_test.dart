/// What a failed start shows, and that a good one runs the app over its
/// dependencies.
library;

import 'dart:ui' show FrameTiming;

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/widget/app_error.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l/l.dart';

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
      isA<App>().having(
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

  testWidgets('the start logs how long the first frame took, once', (
    tester,
  ) async {
    // Starts of other tests still wait for a frame to report.
    tester.binding.platformDispatcher.onReportTimings?.call([
      FrameTiming(
        vsyncStart: 0,
        buildStart: 0,
        buildFinish: 0,
        rasterStart: 0,
        rasterFinish: 0,
        rasterFinishWallTime: 0,
      ),
    ]);
    final lines = <String>[];
    final logged = l.listen((message) {
      if ('${message.message}'.contains('first frame')) {
        lines.add('${message.message}');
      }
    });
    addTearDown(logged.cancel);
    final startedAt = DateTime.now();
    await tester.runAsync(
      () => $initializeApp(
        environment: testEnvironment(),
        run: (_) {},
        onSuccess: (dependencies) => addTearDown(dependencies.dispose),
      ),
    );

    // The engine's report of a frame on the screen 5 s after the start.
    FrameTiming frameAt(DateTime rasterized) => FrameTiming(
      vsyncStart: 0,
      buildStart: 0,
      buildFinish: 0,
      rasterStart: 0,
      rasterFinish: 0,
      rasterFinishWallTime: rasterized.microsecondsSinceEpoch,
    );
    final report = tester.binding.platformDispatcher.onReportTimings!;
    report([frameAt(startedAt.add(const Duration(seconds: 5)))]);
    tester.binding.platformDispatcher.onReportTimings?.call([
      frameAt(startedAt.add(const Duration(seconds: 9))),
    ]);
    await tester.runAsync(pumpEventQueue);
    // Lets the held first frame go.
    tester.binding.scheduleFrame();
    await tester.pump();

    expect(lines, hasLength(1));
    final ms = int.parse(
      RegExp(r'first frame \| (\d+) ms').firstMatch(lines.single)!.group(1)!,
    );
    expect(ms, inInclusiveRange(4000, 5000));
  });
}
