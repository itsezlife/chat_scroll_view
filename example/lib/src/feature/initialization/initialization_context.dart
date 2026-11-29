import 'package:chat_scroll_view_example/src/feature/initialization/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/features/logs/data/diagnostics_journal.dart';

/// Transient objects used only while composing `Dependencies`.
///
/// What a later step needs from an earlier one but the running app does not
/// read: they stay here and never become fields of the container.
final class InitializationContext {
  /// An empty scratch pad over [environment].
  InitializationContext(this.environment);

  /// What the run takes from outside the app.
  final InitializationEnvironment environment;

  /// The process's diagnostics journal, which the services are made over;
  /// null when the run does not own the process, and the services keep one
  /// in memory.
  DiagnosticsJournal? journal;
}
