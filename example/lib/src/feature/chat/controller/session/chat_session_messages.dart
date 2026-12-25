import 'dart:async';

import 'package:attach_model/attach_model.dart' show AttachItemId, PlannedSend;
import 'package:chat_outbox/chat_outbox.dart'
    show EditSettlement$Rejected, OutboxSendPhase;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatScrollController, IChatMessage;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart'
    show ChatAttachMessages;
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:content_model/content_model.dart' show MediaItem;
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter/widgets.dart' show Rect, WidgetsBinding;
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// The open chat's messages on their way: what the user sends, edits and
/// deletes in it, and what the outbox tells of that.
///
/// The outbox is the app's and outlives the chat; what is freed here is the
/// chat's hold on it.
final class ChatSession$Messages {
  /// The messages of [chat], sent under [rights] by the user [self] answers.
  /// [scroll] says whether a new row is seen to land.
  ChatSession$Messages(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required SelfUser? Function() self,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required ChatScrollController scroll,
    required ChatSurfaces surfaces,
  }) : _chat = chat,
       _self = self,
       _feedback = feedback,
       _rights = rights,
       _scroll = scroll,
       _surfaces = surfaces {
    final binding = chat.outbox.binding;
    rights.host.followSendInFlight(binding.sendInFlight);
    teardowns.add(binding.followCapabilities(rights.host.capabilities));
    delivery = MessageDelivery$Outbox(
      binding,
      askForSource: surfaces.askForLostSource,
    );
    chat.outbox.addNoticeListener(_onNotice);
    teardowns
      ..add(() => chat.outbox.removeNoticeListener(_onNotice))
      ..add(_$sentListeners.clear);
  }

  final OpenedChat _chat;
  final SelfUser? Function() _self;
  final ChatSession$Feedback _feedback;
  final ChatSession$Rights _rights;
  final ChatScrollController _scroll;
  final ChatSurfaces _surfaces;

  /// How the user's own messages are on their way, for the rows and the
  /// menu.
  late final MessageDelivery delivery;

  final List<VoidCallback> _$sentListeners = [];

  /// Hears each send the outbox accepted, until the chat closes.
  void addSentListener(VoidCallback listener) => _$sentListeners.add(listener);

  /// Whether [message] is the user's own: what the row's side, the follow of
  /// the tail and the unread count all ask.
  bool isSelf(IChatMessage message) => message.isFrom(_self()?.id);

  /// Sends what the composer produced: its body, and its link preview and
  /// `invertMedia` as the message's payload, which the demo sources keep
  /// and the bubbles read as a received message's.
  Future<void> sendComposed(ChatOutgoingMessage message) =>
      sendText(message.body, payload: message.toJson()..remove('body'));

  /// Sends [text] as one send of the chat: in slow mode the next send waits
  /// an interval, and this one is pending until it lands. [payload] is the
  /// rest of the message (its link preview, `invertMedia`).
  ///
  /// Every chat sends through the outbox, the backend's too: its row shows
  /// at once and the outbox's own checks hold a send slow mode refuses.
  Future<void> sendText(
    String text, {
    Map<String, Object?> payload = const {},
  }) async {
    final sent = _chat.outbox.sendText(
      text,
      extras: payload,
      atBottom: _scroll.isAtTail.value,
    );
    if (sent != null) _onSent();
  }

  /// Sends the attach sheet's plan through the outbox. A server that takes
  /// no media refuses it, which shows as any other denial of the chat.
  void sendPlanned(
    List<PlannedSend> sends, {
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  }) {
    // An outbox row shows its items as media: its text is the caption.
    // The messages go in at the platform's pace, each once its previews
    // are read; the first accepted starts slow mode's wait.
    var started = false;
    unawaited(
      _chat.outbox.sendPlannedInTurn(
        sends,
        bodies: [for (final send in sends) ChatAttachMessages.captionOf(send)],
        prepared: prepared,
        sources: sources,
        origins: origins,
        atBottom: () => _feedback.isClosed ? null : _scroll.isAtTail.value,
        onAccepted: (_) {
          if (started || _feedback.isClosed) return;
          started = true;
          _onSent();
        },
      ),
    );
  }

  // A send the outbox accepted starts slow mode's wait.
  void _onSent() {
    _rights.host.startInterval();
    for (final listener in List.of(_$sentListeners, growable: false)) {
      listener();
    }
  }

  /// Saves [text] as the message [messageId]'s; the server keeps the edit.
  Future<void> edit(int messageId, String text) async =>
      _chat.outbox.edit(messageId, text);

  /// Deletes the messages [ids], through the outbox: the server keeps the
  /// delete, so the message stays gone after a restart.
  void delete(Iterable<int> ids) =>
      _chat.outbox.binding.deleteMessages(ids.toList());

  /// Takes [item] out of the album [messageId]; its other items and its
  /// caption stay.
  void deleteItem(int messageId, MediaItem item) =>
      _chat.outbox.removeItem(messageId, item.id);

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
    }
  }
}
