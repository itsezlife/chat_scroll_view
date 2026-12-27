import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/theme/glass_header_metrics.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatOpeningArea, ChatOpeningController;
import 'package:flutter/widgets.dart';

/// What stands for the messages of a chat until they are there, in the chat's
/// own colours and between its header and its composer.
class ChatOpeningForms extends StatelessWidget {
  /// The forms [controller] says; [failure] is what went wrong.
  const ChatOpeningForms({required this.controller, this.failure, super.key});

  /// Says which form stands.
  final ChatOpeningController controller;

  /// What went wrong; null once the chat is there.
  final Widget? failure;

  @override
  Widget build(BuildContext context) {
    final pill = MessageTokensScope.of(context).servicePill;
    final safe = MediaQuery.viewPaddingOf(context);
    final insets = EdgeInsets.only(
      top: safe.top + GlassHeaderMetrics.barHeight,
      bottom: safe.bottom + ChatViewportInsets.composerSeed,
    );
    return ChatOpeningArea(
      controller: controller,
      insets: insets,
      fill: pill.fill,
      ink: pill.text,
      semanticLabel: context.l10n.chatOpening,
      // From the bottom up, as the messages they stand for.
      skeleton: (context) => ListView.builder(
        reverse: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: insets,
        // The viewport's own placeholder rows, so nothing moves where the
        // chat lands with some of them still to load.
        itemBuilder: (context, _) => const MessageSkeleton(),
      ),
      failure: (_) => failure ?? const SizedBox.shrink(),
    );
  }
}
