import 'dart:async';

import 'package:chat_scroll_view_example/src/app/environment_specific/cache_directory.dart'
    as environment_specific;
import 'package:chat_scroll_view_example/src/common/constant/demo_config.dart';
import 'package:chat_scroll_view_example/src/common/frame_rate_boost.dart';
import 'package:chat_scroll_view_example/src/common/pointer_tape.dart';
import 'package:chat_scroll_view_example/src/common/pre_ime_back.dart';
import 'package:chat_scroll_view_example/src/common/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/controller_observer.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/error_log.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/initialization_context.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/initialization_metrics.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/listener_errors.dart';
import 'package:chat_scroll_view_example/src/features/logs/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/features/logs/data/journal_store.dart';
import 'package:content_model/content_model.dart' show ChatDiagnostics;
import 'package:control/control.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show BrowserContextMenu;
import 'package:http_bytes_cache/http_bytes_cache.dart' show BytesDiagnostics;
import 'package:l/l.dart';
import 'package:mpx/mpx.dart' show CacheDiagnosticsBridge;
import 'package:mpx_core/mpx_core.dart' show MpxDiagnostics;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Initializes the app and returns its [Dependencies].
///
/// Runs the steps in order, each over the container the earlier ones filled:
/// first the process's own steps when [environment] owns the process, then
/// the app's. A step that throws ends the run with its name.
Future<Dependencies> $initializeDependencies({
  InitializationEnvironment environment = const InitializationEnvironment(),
  void Function(int progress, String message)? onProgress,
}) async {
  final dependencies = Dependencies();
  final context = InitializationContext(environment);
  final steps = <String, _InitializationStep>{
    if (environment.ownsProcess) ..._processSteps,
    ..._dependencySteps,
  };
  final totalSteps = steps.length;
  var currentStep = 0;
  final stepMetrics = <InitializationStepMetric>[];
  final overall = Stopwatch()..start();
  for (final step in steps.entries) {
    final stepWatch = Stopwatch()..start();
    try {
      currentStep++;
      final percent = (currentStep * 100 ~/ totalSteps).clamp(0, 100);
      onProgress?.call(percent, step.key);
      l.v6(
        'Initialization '
        '| ${currentStep.toString().padLeft(2, '0')}/'
        '${totalSteps.toString().padLeft(2, '0')} '
        '($percent%) | "${step.key}"',
      );
      await step.value(dependencies, context);
      stepWatch.stop();
      stepMetrics.add(
        InitializationStepMetric(name: step.key, elapsed: stepWatch.elapsed),
      );
      l.v6(
        'Initialization | benchmark | "${step.key}" | '
        '${stepWatch.elapsedMilliseconds} ms',
      );
    } on Object catch (error, stackTrace) {
      stepWatch.stop();
      l.e('Initialization failed at step "${step.key}": $error', stackTrace);
      Error.throwWithStackTrace(
        InitializationStepError(step: step.key, error: error),
        stackTrace,
      );
    }
  }
  overall.stop();
  l.v6(
    'Initialization | benchmark | total | ${overall.elapsedMilliseconds} ms',
  );
  dependencies.initializationMetrics = InitializationMetrics(
    steps: List.unmodifiable(stepMetrics),
    completedAt: DateTime.now(),
  );
  return dependencies;
}

/// A step of the initialization failed: [step] names it, [error] is why.
final class InitializationStepError extends Error {
  /// The failure of [step] with [error].
  InitializationStepError({required this.step, required this.error});

  /// The step's name, as the steps declare it.
  final String step;

  /// What the step threw.
  final Object error;

  @override
  String toString() => 'Initialization failed at step "$step": $error';
}

typedef _InitializationStep =
    FutureOr<void> Function(
      Dependencies dependencies,
      InitializationContext context,
    );

// What only the process's start sets: process-wide policies a test leaves as
// the test binding set them. Errors first, so every later failure is logged
// in full.
final Map<String, _InitializationStep> _processSteps =
    <String, _InitializationStep>{
      'Route errors to the log': (_, _) => logEveryError(),
      // Before anything that notifies exists: the packages leave the policy to
      // the host.
      'Report listener errors': (_, _) => reportListenerErrors(),
      'Observe controllers': (_, _) {
        Controller.observer = const ControllerObserver();
      },
      'Install the input hooks': (_, _) {
        if (DemoConfig.scrollLab) ScrollLab.install();
        FrameRateBoost.install();
        // In a browser a right-click opens the browser's own menu over the
        // app's (message menus, the composer's, the panel's) unless the app
        // takes it over.
        if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
        bindExamplePreImeBack(
          onBack: DemoConfig.scrollLab
              ? () => PointerTape.note(TapeSystemEvent.backPreIme)
              : null,
        );
      },
    };

// The order is the dependency order: each step reads what the ones above it
// made.
final Map<String, _InitializationStep> _dependencySteps =
    <String, _InitializationStep>{
      // First, so every later step's events are in it. A test keeps the
      // services' own journal in memory and touches no process policy.
      'Open the diagnostics journal': (_, context) async {
        if (context.environment.ownsProcess) {
          context.journal = await _openProcessJournal();
        }
      },
      // Only a chat that reads the backend needs it (CHAT_SOURCE=backend).
      'Connect the backend': (_, _) async {
        if (DemoConfig.chatSource != 'backend') return;
        await Supabase.initialize(
          url: DemoConfig.supabaseUrl,
          publishableKey: DemoConfig.supabasePublishableKey,
        );
      },
      // Stores and the emoji catalogue before the first frame, so the
      // panel's last page and the recents are there when it first paints.
      'Create the app services': (dependencies, context) async {
        dependencies.services = await context.environment.createServices(
          journal: context.journal,
        );
      },
    };

// The diagnostics journal of the process: every chat package's events
// through `ChatDiagnostics.current`, the media side's through
// `MpxDiagnostics.current` as `JournalSource.media` records, and the bytes
// cache's bridged into the media side's (`CacheDiagnosticsBridge`, category
// `cache`). It lives as long as the process.
//
// A store that cannot open leaves the journal in memory for this run: the
// logs are a tool, and a full disk must not stop the app starting.
Future<DiagnosticsJournal> _openProcessJournal() async {
  JournalStore store;
  try {
    store = await JournalStore.open(
      directory: await environment_specific.$appCacheDirectory(
        'diagnostics_journal',
      ),
      capBytes: DiagnosticsJournal.defaultCapBytes,
    );
  } on Object catch (error, stackTrace) {
    l.w('The diagnostics journal stays in memory: $error', stackTrace);
    store = MemoryJournalStore();
  }
  final journal = DiagnosticsJournal(store: store);
  ChatDiagnostics.current = journal.chatDiagnostics;
  MpxDiagnostics.current = journal.mediaDiagnostics;
  BytesDiagnostics.current = CacheDiagnosticsBridge.policy;
  // Restored behind the start: what arrives meanwhile goes after it.
  unawaited(journal.restore());
  return journal;
}
