import 'package:chat_ui/src/view_once/view_once_controller.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/widgets.dart';

/// The bubble of a view-once item in its row: it leaves its place empty while
/// the item is on its surface, and shows [child] again once the surface has
/// gone. The row of a spent one is a `SpentMediaRow`'s by then.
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
      state.request?.entry.item.id == itemId && state is! ViewOnceState$Closed;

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
