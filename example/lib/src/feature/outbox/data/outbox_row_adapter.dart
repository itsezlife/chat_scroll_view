import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart'
    show AccountSession;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outgoing_payload.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart' show MediaItem, MediaItemId;

/// The app's message model as a chat's binding builds and changes rows of
/// it: [UserChatMessage] rows from the user's [OutgoingPayload]s and
/// [MessageEdit]s, dated in local time.
final class OutboxRowAdapter$UserChatMessage
    implements OutboxRowAdapter<OutgoingPayload, MessageEdit> {
  /// Rows sent as [session]'s user, their items' pictures [media]'s.
  const OutboxRowAdapter$UserChatMessage({
    required AccountSession session,
    required OutgoingMedia media,
  }) : _session = session,
       _media = media;

  final AccountSession _session;
  final OutgoingMedia _media;

  @override
  IChatMessage rowOf(
    OutgoingMessage message,
    OutgoingPayload payload, {
    required DateTime at,
  }) => UserChatMessage(
    id: message.position,
    sender: payload.sender,
    senderId: _session.user?.id,
    createdAt: at.toLocal(),
    updatedAt: at.toLocal(),
    content: payload.body,
    payload: payload.extras,
    media: _mediaOf(message, payload),
  );

  // The message's items as the row shows them: each one the outbox still
  // holds, by its id and local key, with what the payload says it is. A
  // restored message's sources are known again here.
  List<MediaItem> _mediaOf(OutgoingMessage message, OutgoingPayload payload) {
    for (final fact in payload.items) {
      if (fact.source case final source?) {
        _media.know(fact.mediaKey, source, descriptor: fact.mediaDescriptor);
      }
    }
    final facts = {for (final item in payload.items) item.mediaKey: item};
    return [
      for (final item in message.items)
        if (facts[item.localKey.mediaKey] case final fact?)
          fact.toMediaItem(id: item.id, localKey: item.localKey),
    ];
  }

  // Nothing of the message can be shown; the user can still delete it.
  @override
  IChatMessage undecodableRowOf(
    OutgoingMessage message, {
    required DateTime at,
  }) => UserChatMessage(
    id: message.position,
    sender: _session.user?.name ?? '',
    senderId: _session.user?.id,
    createdAt: at.toLocal(),
    updatedAt: at.toLocal(),
    content: '…',
  );

  // The server answers no server keys: the row keeps the media it showed,
  // under the local keys its pictures are cached under (the stored copy
  // names the same keys, for the history after a restart).
  @override
  IChatMessage sentRowOf(
    OutgoingSent<OutgoingPayload> sent, {
    required IChatMessage? previous,
    required DateTime at,
  }) {
    final payload = sent.payloadAsStored ?? sent.payload;
    return UserChatMessage(
      id: sent.position,
      sender: payload.sender,
      senderId: _session.user?.id,
      createdAt: at.toLocal(),
      updatedAt: at.toLocal(),
      content: payload.body,
      payload: payload.extras,
      media: previous?.media ?? const [],
    );
  }

  @override
  IChatMessage redated(IChatMessage row, DateTime at) =>
      _copyOf(_user(row), createdAt: at.toLocal(), updatedAt: at.toLocal());

  @override
  IChatMessage withoutItem(IChatMessage row, MediaItemId item) => _copyOf(
    _user(row),
    media: [
      for (final kept in row.media)
        if (kept.id != item) kept,
    ],
  );

  @override
  IChatMessage renumbered(IChatMessage row, int id) =>
      _copyOf(_user(row), id: id);

  @override
  MessageEdit? contentOf(IChatMessage row) => switch (row) {
    UserChatMessage(:final content, :final createdAt, :final updatedAt) =>
      MessageEdit(
        body: content,
        editedAt: updatedAt == createdAt ? null : updatedAt.toUtc(),
      ),
    _ => null,
  };

  @override
  IChatMessage? showing(IChatMessage row, MessageEdit content) {
    if (row case final UserChatMessage row) {
      final updatedAt = content.editedAt?.toLocal() ?? row.createdAt;
      if (row.content == content.body && row.updatedAt == updatedAt) {
        return null;
      }
      return UserChatMessage(
        id: row.id,
        sender: row.sender,
        senderId: row.senderId,
        createdAt: row.createdAt,
        updatedAt: updatedAt,
        content: content.body,
        isProtected: row.isProtected,
        media: row.media,
        payload: row.payload,
      );
    }
    return null;
  }

  @override
  DateTime? sentAtOf(OutgoingPayload payload) => payload.sentAt;

  static UserChatMessage _user(IChatMessage row) => switch (row) {
    final UserChatMessage row => row,
    _ => throw ArgumentError.value(row, 'row', 'Not a user message'),
  };

  // [row] with its body as parsed.
  static UserChatMessage _copyOf(
    UserChatMessage row, {
    int? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<MediaItem>? media,
  }) => UserChatMessage.preParsed(
    id: id ?? row.id,
    sender: row.sender,
    senderId: row.senderId,
    createdAt: createdAt ?? row.createdAt,
    updatedAt: updatedAt ?? row.updatedAt,
    body: row.body,
    isProtected: row.isProtected,
    media: media ?? row.media,
    payload: row.payload,
  );
}
