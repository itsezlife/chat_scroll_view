import 'package:chat_outbox/chat_outbox.dart'
    show EditSettlement$Rejected, OutboxSendPhase;
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;

/// The open chat's messages on their way: whose they are, how far each got,
/// and what the outbox tells of them. Sending, editing and deleting are the
/// chat's commands (`ChatActions`).
///
/// The outbox is the app's and outlives the chat; what is freed here is the
/// chat's hold on it.
final class ChatSession$Messages {
  /// The messages of [chat], sent under [rights] by the user [self] answers.
  ChatSession$Messages(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required SelfUser? Function() self,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required ChatSurfaces surfaces,
  }) : _chat = chat,
       _self = self,
       _feedback = feedback,
       _rights = rights,
       _surfaces = surfaces {
    final binding = chat.outbox.binding;
    rights.host.followSendInFlight(binding.sendInFlight);
    teardowns.add(binding.followCapabilities(rights.host.capabilities));
    delivery = MessageDelivery$Outbox(
      chat.outbox,
      askForSource: surfaces.askForLostSource,
    );
    chat.outbox.addNoticeListener(_onNotice);
    teardowns.add(() => chat.outbox.removeNoticeListener(_onNotice));
  }

  final OpenedChat _chat;
  final SelfUser? Function() _self;
  final ChatSession$Feedback _feedback;
  final ChatSession$Rights _rights;
  final ChatSurfaces _surfaces;

  /// How the user's own messages are on their way, for the rows and the
  /// menu.
  late final MessageDelivery delivery;

  /// Whether [message] is the user's own: what the row's side, the follow of
  /// the tail and the unread count all ask.
  bool isSelf(IChatMessage message) => message.isFrom(_self()?.id);

  /// The newest loaded messages the server stores, the newest first, by the
  /// server's id.
  List<({int id, bool own})> recent() {
    final OpenedChat(:source, :outbox) = _chat;
    final newest = source.newestKnownId;
    if (newest == null) return const [];
    return [
      for (var id = newest; id > newest - _recentReach && id >= 0; id--)
        if ((outbox.reactions.serverIdAt(id), source.getMessage(id)) case (
          final serverId?,
          final message?,
        ))
          (id: serverId, own: isSelf(message)),
    ];
  }

  static const int _recentReach = 64;

  /// Tells [notices], which nobody showed the chat to hear, once its first
  /// frame is built and its bulletins are a surface.
  void tellMissed(List<OutboxNotice> notices) {
    if (notices.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_feedback.isClosed) notices.forEach(_onNotice);
    });
  }

  void _onNotice(OutboxNotice notice) {
    switch (notice) {
      // A send's start and end, spoken by assistive technology.
      case OutboxNotice$SendPhase(:final phase):
        _surfaces.announce(switch (phase) {
          OutboxSendPhase.started => DeliveryGlyph.sending,
          OutboxSendPhase.sent => DeliveryGlyph.sent,
          OutboxSendPhase.failed => DeliveryGlyph.notSent,
        });
      case OutboxNotice$Denied(:final action, :final reason):
        _rights.host.showDenied(action, reason);
      case OutboxNotice$EditSettled(settlement: EditSettlement$Rejected()):
        _feedback.showEditFailed();
      case OutboxNotice$EditSettled():
        break;
      case OutboxNotice$EditLost():
        _feedback.showEditLost();
    }
  }
}
