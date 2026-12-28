import 'package:chat_outbox/chat_outbox.dart'
    show OutgoingAppearance, OutgoingAppearancePolicy;
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:flutter/foundation.dart';

/// A [MessageDelivery] a test sets by hand: one status per message id, told
/// as it is set, and the retries and entrances the rows asked for.
final class MessageDelivery$Fake implements MessageDelivery {
  final ValueNotifier<Map<int, DeliveryGlyph>> _glyphs = ValueNotifier({});

  /// The messages whose retry was asked, in order.
  final List<int> retried = [];

  /// The messages whose entrance was asked, in order.
  final List<int> entered = [];

  /// The message [messageId] shows [glyph] from now on.
  void show(int messageId, DeliveryGlyph glyph) =>
      _glyphs.value = {..._glyphs.value, messageId: glyph};

  /// Frees the listenable of [changes].
  void dispose() => _glyphs.dispose();

  @override
  Listenable get changes => _glyphs;

  @override
  DeliveryGlyph? glyphOf(int messageId) => _glyphs.value[messageId];

  @override
  bool isSending(int messageId) => glyphOf(messageId) == DeliveryGlyph.sending;

  @override
  bool isFailed(int messageId) => glyphOf(messageId) == DeliveryGlyph.notSent;

  @override
  bool isEditPending(int messageId) => false;

  @override
  Future<void> retry(int messageId) async => retried.add(messageId);

  @override
  OutgoingAppearance? entranceOf(
    int messageId, {
    required bool atBottom,
    required bool reduceMotion,
    OutgoingAppearancePolicy? policy,
  }) {
    entered.add(messageId);
    return null;
  }
}
