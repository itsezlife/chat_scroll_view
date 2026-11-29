import 'package:control/control.dart';
import 'package:l/l.dart';

/// The one observer of every controller: logs creation and disposal, each
/// handler with its duration, state changes and handler errors.
///
/// A controller's own `handle` forwards its errors here, so an operation that
/// failed is in the log with its controller, its handler and its meta, not
/// lost in a zone.
class ControllerObserver implements IControllerObserver {
  /// The observer; stateless, so one const instance serves the process.
  const ControllerObserver();

  static String _kind(Controller controller) =>
      controller is StateController ? 'StateController' : 'Controller';

  @override
  void onCreate(Controller controller) =>
      l.v6('${_kind(controller)} | ${controller.name}.new');

  @override
  void onDispose(Controller controller) =>
      l.v5('${_kind(controller)} | ${controller.name}.disposed');

  @override
  void onHandler(HandlerContext context) {
    final label =
        '${_kind(context.controller)} | '
        '${context.controller.name}.${context.name}';
    final stopwatch = Stopwatch()..start();
    l.d(label, context.meta);
    context.done.whenComplete(() {
      stopwatch.stop();
      l.d('$label | duration: ${stopwatch.elapsed}', context.meta);
    });
  }

  @override
  void onStateChanged<S extends Object>(
    StateController<S> controller,
    S prevState,
    S nextState,
  ) {
    final context = Controller.context;
    if (context == null) {
      // A state change outside a handler: a data-only push.
      l.d('StateController | ${controller.name} | $prevState -> $nextState');
    } else {
      l.d(
        'StateController | ${controller.name}.${context.name} | '
        '$prevState -> $nextState',
        context.meta,
      );
    }
  }

  @override
  void onError(Controller controller, Object error, StackTrace stackTrace) {
    final context = Controller.context;
    l.w(
      '${_kind(controller)} | ${controller.name}'
      '${context == null ? '' : '.${context.name}'} | $error',
      stackTrace,
      context?.meta,
    );
  }
}
