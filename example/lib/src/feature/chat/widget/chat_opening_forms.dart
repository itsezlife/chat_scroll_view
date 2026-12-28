import 'package:chat_outbox/chat_outbox.dart'
    show OutgoingAppearance, OutgoingAppearancePolicy;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_lead.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatOpeningArea, ChatOpeningController;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MessageMediaStateScope;

/// What stands for the messages of a chat until they are there, in the chat's
/// own colours and between its header and its composer, the keyboard or panel
/// under it included.
///
/// The messages the user sends meanwhile are among it, as the chat will show
/// them ([ChatLead.sent]).
class ChatOpeningForms extends StatefulWidget {
  /// The forms [controller] says, between [topPadding] and [bottomPadding], in
  /// the chat of [lead]; [failure] is what went wrong.
  const ChatOpeningForms({
    required this.controller,
    required this.topPadding,
    required this.bottomPadding,
    required this.lead,
    this.failure,
    super.key,
  });

  /// Says which form stands.
  final ChatOpeningController controller;

  /// The room the header takes.
  final ValueListenable<double> topPadding;

  /// The room the composer takes, with the keyboard or panel under it.
  final ValueListenable<double> bottomPadding;

  /// What was sent meanwhile; null in a chat whose composer could not be made.
  final ChatLead? lead;

  /// What went wrong; null once the chat is there.
  final Widget? failure;

  @override
  State<ChatOpeningForms> createState() => _ChatOpeningFormsState();
}

class _ChatOpeningFormsState extends State<ChatOpeningForms> {
  // The rows' own: nothing of them is selected.
  late final ChatSelectionController _selection = ChatSelectionController();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  // From the bottom up, as the messages they stand for: the messages sent, and
  // over them [others].
  Widget _rows(ChatLead lead, EdgeInsets insets, {required bool others}) {
    final sent = lead.sent.value;
    return MessageMediaStateScope(
      state: lead.mediaState,
      child: ListView.builder(
        reverse: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: insets,
        itemCount: others ? null : sent.length,
        // The viewport's own placeholder rows, so nothing moves where the
        // chat lands with some of them still to load.
        itemBuilder: (context, index) => index >= sent.length
            ? const MessageSkeleton()
            : MessageBubble(
                key: ValueKey(sent[index].id),
                message: sent[index],
                isOutgoing: true,
                runLayout: MessageRunLayout(
                  isFirstInSenderRun: index == sent.length - 1,
                  isLastInSenderRun: index == 0,
                ),
                selection: _selection,
                host: lead.bodies.host,
                delivery: const _SentAhead(),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pill = MessageTokensScope.of(context).servicePill;
    final lead = widget.lead;
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.topPadding,
        widget.bottomPadding,
        lead?.sent,
      ]),
      builder: (context, _) {
        final insets = EdgeInsets.only(
          top: widget.topPadding.value,
          bottom: widget.bottomPadding.value,
        );
        return ChatOpeningArea(
          controller: widget.controller,
          insets: insets,
          fill: pill.fill,
          ink: pill.text,
          semanticLabel: context.l10n.chatOpening,
          skeleton: (_) => lead == null
              ? const SizedBox.shrink()
              : _rows(lead, insets, others: true),
          sent: lead == null ? null : (_) => _rows(lead, insets, others: false),
          failure: (_) => widget.failure ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

/// The delivery of a message sent before its chat was there: on its way.
final class _SentAhead implements MessageDelivery {
  const _SentAhead();

  @override
  Listenable get changes => const _Never();

  @override
  DeliveryGlyph? glyphOf(int messageId) => DeliveryGlyph.sending;

  @override
  bool isSending(int messageId) => true;

  @override
  bool isFailed(int messageId) => false;

  @override
  bool isEditPending(int messageId) => false;

  @override
  Future<void> retry(int messageId) async {}

  @override
  OutgoingAppearance? entranceOf(
    int messageId, {
    required bool atBottom,
    required bool reduceMotion,
    OutgoingAppearancePolicy? policy,
  }) => null;
}

final class _Never implements Listenable {
  const _Never();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
