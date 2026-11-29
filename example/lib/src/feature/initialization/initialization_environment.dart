import 'package:chat_scroll_view_example/src/app/app_services.dart';
import 'package:chat_scroll_view_example/src/features/logs/data/diagnostics_journal.dart';

/// Makes the app's services over the process's [journal], or over one of
/// their own when it is null.
typedef AppServicesFactory =
    Future<AppServices> Function({DiagnosticsJournal? journal});

/// What the initialization takes from outside the app: the process it runs
/// in, and the platform's adapters, or a test's stand-ins for them.
///
/// The default is the app's own start. A test composes the same steps over
/// fakes and leaves the process as the test binding set it up.
final class InitializationEnvironment {
  /// The environment of the app's start, or of a test that replaces parts.
  const InitializationEnvironment({
    this.ownsProcess = true,
    this.createServices = AppServices.platform,
  });

  /// Whether this run is the process's start, and so installs what is the
  /// process's alone: the error routing, the listener error policy, the
  /// controller observer, the input hooks, and the journal as the
  /// destination of every diagnostics policy.
  ///
  /// False in a test: those are the test binding's, and a test that changed
  /// them would leak into the tests after it.
  final bool ownsProcess;

  /// Makes the services; the platform's unless a test passes its own.
  final AppServicesFactory createServices;
}
