import 'dart:async';
import 'dart:ui' show FramePhase;

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/platform/host_environment.dart'
    as environment_specific;
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:l/l.dart';

/// Initializes the app and runs it over its [Dependencies].
///
/// The first frame waits until every step has run, so the app never paints
/// half made. A run that fails or takes longer than [timeout] lets the frame
/// go and throws, naming the step it was at; `bootstrap` then shows why.
///
/// [environment] is the app's own start, over the build's defines, unless a
/// test passes its own; [run]
/// is `runApp` unless a test replaces it.
///
/// Once the first frame is on the screen its time from this call is logged, in
/// every build mode: `Initialization | benchmark | first frame | N ms`, with
/// how much of it the steps took.
Future<void> $initializeApp({
  InitializationEnvironment? environment,
  void Function(Widget app) run = runApp,
  Duration timeout = const Duration(minutes: 1),
  FutureOr<void> Function(Dependencies dependencies)? onSuccess,
  void Function(Object error, StackTrace stackTrace)? onError,
}) async {
  final startedAt = DateTime.now();
  var latestProgress = 0;
  var latestStep = 'Not started';

  final binding = WidgetsFlutterBinding.ensureInitialized()..deferFirstFrame();
  try {
    final dependencies = await $initializeDependencies(
      // Read here, so a define that means nothing fails the start as a step
      // does.
      environment:
          environment ??
          InitializationEnvironment(config: AppConfig.fromEnvironment()),
      onProgress: (progress, message) {
        latestProgress = progress;
        latestStep = message;
        // On the web the page's loading widget shows the last steps: the
        // page loaded the code up to 90%, and it goes with the first frame.
        environment_specific.$reportBootProgress(90 + progress ~/ 10, message);
      },
    ).timeout(timeout);

    _logFirstFrame(startedAt, dependencies.initializationMetrics.total);

    // The first frame goes once the app is in the tree.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      binding.allowFirstFrame();
      l.i('App initialized');
      onSuccess?.call(dependencies);
    });
    run(dependencies.inject(App.configured(dependencies.config)));
  } on TimeoutException catch (error, stackTrace) {
    final timeoutError = TimeoutException(
      'Initialization timed out after ${error.duration?.inSeconds ?? 0}s '
      'at step "$latestStep" ($latestProgress%)',
      error.duration,
    );
    binding.allowFirstFrame();
    onError?.call(timeoutError, stackTrace);
    Error.throwWithStackTrace(timeoutError, stackTrace);
  } on Object catch (error, stackTrace) {
    binding.allowFirstFrame();
    onError?.call(error, stackTrace);
    rethrow;
  }
}

// Frames are held until the app is in the tree, so the first one the engine
// reports is the app's own.
void _logFirstFrame(DateTime startedAt, Duration steps) {
  late final TimingsCallback report;
  report = (timings) {
    SchedulerBinding.instance.removeTimingsCallback(report);
    final shownAt = DateTime.fromMicrosecondsSinceEpoch(
      timings.first.timestampInMicroseconds(FramePhase.rasterFinishWallTime),
    );
    l.i(
      'Initialization | benchmark | first frame | '
      '${shownAt.difference(startedAt).inMilliseconds} ms '
      '(steps ${steps.inMilliseconds} ms)',
    );
  };
  SchedulerBinding.instance.addTimingsCallback(report);
}
