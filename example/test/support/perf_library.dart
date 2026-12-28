/// The measurement library of the device suites, as the host tests read it:
/// the pure parts of `integration_test/chat_perf` and
/// `integration_test/panel_perf` (metrics, reports, scenario scripts, gates).
///
/// The one file of `test/` that reaches into `integration_test/`. A test
/// imports this library, so it can move without its imports breaking.
library;

export '../../integration_test/chat_perf/bench_setup.dart';
export '../../integration_test/chat_perf/chat_perf_test.dart' show allScenarios;
export '../../integration_test/chat_perf/churn.dart';
export '../../integration_test/chat_perf/corpus.dart';
export '../../integration_test/chat_perf/corpus_rich.dart';
export '../../integration_test/chat_perf/gesture_driver.dart';
export '../../integration_test/chat_perf/ime_comparability.dart';
export '../../integration_test/chat_perf/keyboard_ramp.dart';
export '../../integration_test/chat_perf/metrics.dart';
export '../../integration_test/chat_perf/registry.dart';
export '../../integration_test/chat_perf/report_document.dart';
export '../../integration_test/chat_perf/scale.dart';
export '../../integration_test/chat_perf/scenario_index.dart';
export '../../integration_test/chat_perf/scenarios/churn_scenarios.dart';
export '../../integration_test/chat_perf/scenarios/ime_scenarios.dart';
export '../../integration_test/chat_perf/scenarios/keyboard_scenarios.dart';
export '../../integration_test/chat_perf/scenarios/scroll_scenarios.dart';
export '../../integration_test/chat_perf/scenarios/selection_scenarios.dart';
export '../../integration_test/chat_perf/semantics.dart';
export '../../integration_test/chat_perf/table.dart';
export '../../integration_test/chat_perf/trace_counts.dart';
export '../../integration_test/panel_perf/acceptance.dart';
export '../../integration_test/panel_perf/acceptance_runner.dart';
export '../../integration_test/panel_perf/frame_metrics.dart';
export '../../integration_test/panel_perf/report.dart';
