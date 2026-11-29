import 'package:chat_scroll_view_example/src/app/app_services.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/initialization_context.dart'
    show InitializationContext;
import 'package:chat_scroll_view_example/src/feature/initialization/initialization_metrics.dart';
import 'package:flutter/widgets.dart'
    show BuildContext, InheritedWidget, Widget;

/// The app-lifetime objects the running app reads.
///
/// Filled step by step by `$initializeDependencies`, in the order of its
/// steps; the fields are read only after it returns. Transient objects used
/// only during composition live on [InitializationContext], not here.
class Dependencies {
  /// An empty container.
  Dependencies();

  /// The dependencies from the closest [InheritedDependencies].
  factory Dependencies.of(BuildContext context) =>
      InheritedDependencies.of(context);

  /// Puts the dependencies above [child].
  Widget inject(Widget child) =>
      InheritedDependencies(dependencies: this, child: child);

  /// Step timings of the initialization run that filled this container.
  late final InitializationMetrics initializationMetrics;

  /// The long-lived services every screen draws on.
  late final AppServices services;
}

/// {@template inherited_dependencies}
/// Hands the app's [Dependencies] to the subtree.
/// {@endtemplate}
class InheritedDependencies extends InheritedWidget {
  /// {@macro inherited_dependencies}
  const InheritedDependencies({
    required this.dependencies,
    required super.child,
    super.key,
  });

  /// The container the subtree reads.
  final Dependencies dependencies;

  /// The dependencies from the closest instance of this class that encloses
  /// [context], if any.
  static Dependencies? maybeOf(BuildContext context) =>
      (context
                  .getElementForInheritedWidgetOfExactType<
                    InheritedDependencies
                  >()
                  ?.widget
              as InheritedDependencies?)
          ?.dependencies;

  static Never _notFoundInheritedWidgetOfExactType() => throw ArgumentError(
    'Out of scope, not found inherited widget '
        'a InheritedDependencies of the exact type',
    'out_of_scope',
  );

  /// The dependencies from the closest instance of this class that encloses
  /// [context].
  static Dependencies of(BuildContext context) =>
      maybeOf(context) ?? _notFoundInheritedWidgetOfExactType();

  // The container is fixed for the process: nothing below ever rebuilds
  // because of it.
  @override
  bool updateShouldNotify(InheritedDependencies oldWidget) => false;
}
