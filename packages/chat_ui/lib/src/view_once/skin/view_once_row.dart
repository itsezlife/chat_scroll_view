import 'package:chat_ui/src/view_once/view_once_controller.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/widgets.dart';

/// The row of a view-once item: it leaves its place empty while the item is on
/// its surface, and shows [child] again once the item is back, or, for a spent
/// one, as soon as it goes.
class ViewOnceRow extends StatelessWidget {
  /// The row [child] of [itemId], which [once] may have open.
  const ViewOnceRow({
    required this.once,
    required this.itemId,
    required this.child,
    super.key,
  });

  /// Plays the item.
  final ViewOnceController once;

  /// The row's item.
  final MediaItemId itemId;

  /// The bubble, or the round video's circle.
  final Widget child;

  bool _isAway(ViewOnceState state) =>
      state.request?.entry.item.id == itemId &&
      switch (state) {
        ViewOnceState$Shown() => true,
        ViewOnceState$Leaving(:final isSpent) => !isSpent,
        ViewOnceState$Closed() => false,
      };

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: once,
    builder: (context, state, child) => Visibility(
      visible: !_isAway(state),
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: child!,
    ),
    child: child,
  );
}
