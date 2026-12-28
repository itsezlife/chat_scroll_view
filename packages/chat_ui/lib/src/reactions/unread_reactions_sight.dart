import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chat_ui/src/reactions/unread_reactions_controller.dart';
import 'package:chat_ui/src/reactions/unread_reactions_policy.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// A message's chips row ([child]) under the eyes of the chat's
/// [UnreadReactionsController]: its unread reactions are read once the row
/// is in view.
class UnreadReactionsSight extends StatefulWidget {
  /// The row [id] of the chat, whose message is [message] on the server and
  /// shows [reactions].
  const UnreadReactionsSight({
    required this.controller,
    required this.message,
    required this.id,
    required this.reactions,
    required this.child,
    super.key,
  });

  /// The chat's; null watches nothing (a copy of the row in a menu).
  final UnreadReactionsController? controller;

  /// The message's server id; null for one the server does not store.
  final int? message;

  /// The message's id in the chat.
  final int id;

  /// What the message shows.
  final MessageReactions reactions;

  /// The chips.
  final Widget child;

  @override
  State<UnreadReactionsSight> createState() => _UnreadReactionsSightState();
}

class _UnreadReactionsSightState extends State<UnreadReactionsSight> {
  UnreadReactionsRow? _row;

  UnreadReactionsPolicy get _policy =>
      UnreadReactionsPolicy.of(ReactionChipsGeometry.policyOf(context));

  Rect? _place() => switch (context.findRenderObject()) {
    final RenderBox box when mounted && box.attached && box.hasSize =>
      MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ),
    _ => null,
  };

  void _attach() {
    if ((widget.controller, widget.message) case (
      final controller?,
      final message?,
    )) {
      controller.attach(
        _row = UnreadReactionsRow(
          message: message,
          id: widget.id,
          reactions: widget.reactions,
          policy: _policy,
          place: _place,
        ),
      );
    }
  }

  void _detach(UnreadReactionsSight from) {
    if (_row case final row?) from.controller?.detach(row);
    _row = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_row case final row?) {
      row.policy = _policy;
    } else {
      _attach();
    }
  }

  @override
  void didUpdateWidget(UnreadReactionsSight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller) ||
        oldWidget.message != widget.message ||
        oldWidget.id != widget.id) {
      _detach(oldWidget);
      _attach();
    } else if (_row case final row? when row.reactions != widget.reactions) {
      row.reactions = widget.reactions;
      widget.controller?.changed(row);
    }
  }

  @override
  void dispose() {
    _detach(widget);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
