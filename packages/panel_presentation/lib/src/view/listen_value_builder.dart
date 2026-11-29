import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Rebuilds [builder] with the current value of [listenable] each time it
/// signals.
///
/// Unlike Flutter's `ValueListenableBuilder`, which builds the value it last
/// heard, it reads [ValueListenable.value] on every build, so a value that
/// reads through to its source (a selection, a bridge) builds what it holds
/// now. A [listenable] equal to the last one (a bridge of the same source
/// built afresh) keeps its subscription.
class ListenValueBuilder<T> extends StatefulWidget {
  /// Builds from [listenable] through [builder].
  const ListenValueBuilder({
    required this.listenable,
    required this.builder,
    super.key,
  });

  /// The observed value.
  final ValueListenable<T> listenable;

  /// Builds the subtree for the current value.
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<ListenValueBuilder<T>> createState() => _ListenValueBuilderState<T>();
}

class _ListenValueBuilderState<T> extends State<ListenValueBuilder<T>> {
  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(ListenValueBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() => setState(() {});

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.listenable.value);
}
