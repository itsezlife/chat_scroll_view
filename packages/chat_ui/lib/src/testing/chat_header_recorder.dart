import 'package:chat_ui/src/header/chat_header_controller.dart';
import 'package:chat_ui/src/header/chat_header_state.dart';

/// Records what a [ChatHeaderController] tells its listeners.
final class ChatHeaderRecorder<A> {
  /// Records [controller] until [dispose].
  ChatHeaderRecorder(this.controller) {
    controller
      ..addListener(_onChanged)
      ..addTransitionListener(_onTransition);
  }

  /// The header recorded.
  final ChatHeaderController<A> controller;

  /// Every state told, in order.
  final List<ChatHeaderState<A>> states = [];

  /// The modes before and after every transition told, in order.
  final List<(ChatHeaderMode, ChatHeaderMode)> transitions = [];

  void _onChanged() => states.add(controller.value);

  void _onTransition(ChatHeaderState<A> from, ChatHeaderState<A> to) =>
      transitions.add((from.mode, to.mode));

  /// Stops recording.
  void dispose() => controller
    ..removeListener(_onChanged)
    ..removeTransitionListener(_onTransition);
}
