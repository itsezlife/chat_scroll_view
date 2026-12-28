import 'package:flutter/foundation.dart';

/// Wall-clock timings of one successful initialization run.
///
/// Captured once by `$initializeDependencies`; fixed for the rest of the
/// process.
@immutable
final class InitializationMetrics {
  /// Metrics of [steps], in the order they ran.
  const InitializationMetrics({required this.steps, required this.completedAt});

  /// Step timings in the order the steps ran.
  final List<InitializationStepMetric> steps;

  /// When the last step finished (local time).
  final DateTime completedAt;

  /// The sum of every step's [InitializationStepMetric.elapsed].
  Duration get total =>
      steps.fold(Duration.zero, (sum, step) => sum + step.elapsed);
}

/// Timing of one named initialization step.
@immutable
final class InitializationStepMetric {
  /// A step's timing.
  const InitializationStepMetric({required this.name, required this.elapsed});

  /// The step's name as the steps declare it (diagnostic, not localized).
  final String name;

  /// How long the step took.
  final Duration elapsed;
}
