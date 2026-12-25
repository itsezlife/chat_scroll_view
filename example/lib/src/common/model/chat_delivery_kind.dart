import 'package:chat_outbox/chat_outbox.dart' show DeliveryChat;
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:mpx_core/mpx_core.dart';

/// The class of a conversation, as the auto-download policy and the marks
/// by the time of the user's own messages weigh it.
///
/// Each kind is one of the media core's well-known tags: the policy's
/// presets may let a private chat download more than a channel. A surface of
/// the chat (its bodies' embeds, its stickers and GIFs) attaches with the
/// tag of the chat it shows; the panel attaches with its catalogue's own tag
/// (`PanelCatalogViewport.catalogDownloadContext`).
enum ChatDeliveryKind {
  /// A one-to-one chat.
  privateChat(AutoDownloadContext.privateChats, DeliveryChat.peer),

  /// The chat with oneself (saved messages): a sent message is read at once.
  savedMessages(AutoDownloadContext.privateChats, DeliveryChat.self),

  /// A group chat.
  group(AutoDownloadContext.groups, DeliveryChat.group),

  /// A channel.
  channel(AutoDownloadContext.channels, DeliveryChat.channel);

  const ChatDeliveryKind(this.downloadContext, this.delivery);

  /// The kind of a chat the host opens without naming one.
  static const ChatDeliveryKind standard = group;

  /// The tag this kind's surfaces attach with.
  final AutoDownloadContext downloadContext;

  /// The kind the delivery marks of the user's messages follow
  /// (`DeliveryMark.of`).
  final DeliveryChat delivery;

  /// The chat's kind as the domain names it.
  ChatKind get chatKind => switch (this) {
    privateChat || savedMessages => ChatKind.direct,
    group => ChatKind.group,
    channel => ChatKind.channel,
  };

  /// Whether a video sent here may have a cover of the sender's choice.
  bool get takesCovers => switch (this) {
    savedMessages || channel => true,
    privateChat || group => false,
  };
}
