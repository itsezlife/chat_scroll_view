import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Rebuilds [builder] with the current value of [listenable] whenever it
/// changes.
///
/// A change reported from layout waits for the end of the frame. A pure-Dart
/// seam's `package:listen` value comes in through `ValueListenableBridge`.
class ListenValueBuilder<T> extends StatefulWidget {
  /// Builds from [listenable].
  const ListenValueBuilder({
    required this.listenable,
    required this.builder,
    super.key,
  });

  /// What to follow. Its owner disposes it.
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

  void _onChanged() {
    if (!mounted) return;
    // A change can be reported from layout (a view publishing its extent):
    // the rebuild waits for the end of that frame instead of being scheduled
    // from inside it.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.listenable.value);
}
