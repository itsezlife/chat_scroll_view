import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/initialization/data/app_binding.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/error_log.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/widget/app_error.dart';
import 'package:flutter/widgets.dart';
import 'package:l/l.dart';

/// Starts the demo: initializes it step by step and runs it, or shows why it
/// could not start.
///
/// The process's start lives here and nowhere else: the log, the zone that
/// catches what no code caught, the binding, and the screen a failed start
/// shows. What the app is made of is `$initializeApp`'s.
void bootstrap() => l.capture<void>(
  () => runZonedGuarded<void>(() async {
    // The binding before anything asks for one: there is one per isolate,
    // and this one answers the text actions query once per run.
    AppBinding();
    try {
      await $initializeApp();
    } on Object catch (error, stackTrace) {
      // Without the screen a failed start (an unreadable store, a missing
      // asset) leaves the first frame blank, the error only in the log.
      l.e('Initialization failed: $error', stackTrace);
      runApp(AppError(error: error, stackTrace: stackTrace));
    }
  }, reportTopLevelError),
  // Every log goes through `print`, so `adb logcat -s flutter`, `flutter run`
  // and `grep` all see it. Verbose levels follow `l`'s defaults.
  const LogOptions(
    handlePrint: true,
    printColors: false,
    output: LogOutput.print,
    outputInRelease: true,
  ),
);
