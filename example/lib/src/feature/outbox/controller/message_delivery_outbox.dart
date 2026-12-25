import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:flutter/foundation.dart' show Listenable;

/// The rows' [MessageDelivery] over a chat's outbox binding.
final class MessageDelivery$Outbox implements MessageDelivery {
  /// The delivery of [_chat]'s messages. [askForSource] asks the user for
  /// the file of an item whose upload source was lost, for a retry.
  const MessageDelivery$Outbox(this._chat, {AskForLostSource? askForSource})
    : _askForSource = askForSource;

  final OutboxChat _chat;
  final AskForLostSource? _askForSource;

  OutboxBinding get _binding => _chat.binding;

  @override
  Listenable get changes => _binding.deliveryChanges;

  @override
  DeliveryGlyph? glyphOf(int messageId) =>
      switch (_binding.deliveryOf(messageId)) {
        final mark? => DeliveryGlyph.of(mark),
        null => null,
      };

  @override
  bool isSending(int messageId) => _binding.isSendingAt(messageId);

  @override
  bool isFailed(int messageId) => _binding.isFailedAt(messageId);

  @override
  bool isEditPending(int messageId) => _binding.isEditPendingAt(messageId);

  @override
  Future<void> retry(int messageId) =>
      _chat.retryAt(messageId, askForSource: _askForSource);

  @override
  OutgoingAppearance? entranceOf(
    int messageId, {
    required bool atBottom,
    required bool reduceMotion,
    OutgoingAppearancePolicy? policy,
  }) => _binding.appearanceAt(
    messageId,
    atBottom: atBottom,
    reduceMotion: reduceMotion,
    policy: policy,
  );
}
