import 'package:chat_scroll_view/chat_scroll_view.dart'
    show MessageMenuDelivery;
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';

/// Where a message is on its way, as the menu's policy asks it.
extension MessageMenuDeliveryOf on MessageDelivery {
  /// Where the message [messageId] is: failed, on its way, or with the
  /// server (which a message under a pending edit is).
  MessageMenuDelivery menuDeliveryOf(int messageId) => switch (this) {
    _ when isFailed(messageId) => MessageMenuDelivery.failed,
    _ when isSending(messageId) => MessageMenuDelivery.sending,
    _ => MessageMenuDelivery.sent,
  };
}
