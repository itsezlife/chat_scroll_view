import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart'
    show AccountSession;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart' show MediaItem, MediaItemId;
import 'package:flutter/foundation.dart' show listEquals;

/// The app's message model as a chat's binding builds and changes rows of
/// it: [ChatMessage$User] rows from the user's [OutgoingPayload]s and
/// [MessageEdit]s, dated in local time.
final class OutboxRowAdapter$ChatMessage
    implements OutboxRowAdapter<OutgoingPayload, MessageEdit> {
  /// Rows sent as [session]'s user, their items' pictures [media]'s.
  /// [keptOf] is what the server keeps of the user's items of the message at
  /// a row, for an edit's base.
  const OutboxRowAdapter$ChatMessage({
    required AccountSession session,
    required OutgoingMedia media,
    required Map<MediaItemId, OutgoingMediaItem> Function(int row) keptOf,
  }) : _session = session,
       _media = media,
       _keptOf = keptOf;

  final AccountSession _session;
  final OutgoingMedia _media;
  final Map<MediaItemId, OutgoingMediaItem> Function(int row) _keptOf;

  @override
  IChatMessage rowOf(
    OutgoingMessage message,
    OutgoingPayload payload, {
    required DateTime at,
  }) => ChatMessage$User(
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
    payload.items.forEach(_tellSource);
    final facts = {for (final item in payload.items) item.mediaKey: item};
    return [
      for (final item in message.items)
        if (facts[item.localKey.mediaKey] case final fact?)
          fact.toMediaItem(id: item.id, localKey: item.localKey),
    ];
  }

  void _tellSource(OutgoingMediaItem item) {
    if (item.source case final source?) {
      _media.know(
        item.mediaKey,
        source,
        descriptor: item.mediaDescriptor,
        isMade: item.isMade,
      );
    }
  }

  // Nothing of the message can be shown; the user can still delete it.
  @override
  IChatMessage undecodableRowOf(
    OutgoingMessage message, {
    required DateTime at,
  }) => ChatMessage$User(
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
    return ChatMessage$User(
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
  MessageEdit? contentOf(IChatMessage row) {
    if (row case ChatMessage$User(
      :final content,
      :final createdAt,
      :final updatedAt,
      :final media,
    )) {
      final kept = media.isEmpty
          ? const <MediaItemId, OutgoingMediaItem>{}
          : _keptOf(row.id);
      return MessageEdit(
        body: content,
        editedAt: updatedAt == createdAt ? null : updatedAt.toUtc(),
        media: [
          for (final item in media)
            MessageEditItem(shown: item, outgoing: kept[item.id]),
        ],
      );
    }
    return null;
  }

  @override
  IChatMessage? showing(
    IChatMessage row,
    MessageEdit content, {
    MessageEdit? base,
  }) {
    if (row case final ChatMessage$User row) {
      // The media an edit of an earlier run brings is known again here.
      for (final item in content.uploads) {
        if (item.outgoing case final sent? when !_media.knows(sent.mediaKey)) {
          _tellSource(sent);
        }
      }
      final updatedAt = content.editedAt?.toLocal() ?? row.createdAt;
      final media = switch (base) {
        null => content.mediaOver(row.media),
        // An edit that brings no media leaves the media the row has, but for
        // its spoilers.
        final base when content.uploads.isEmpty => content.spoilersOver(
          row.media,
          base: base,
        ),
        final base => content.mediaOver(row.media, base: base),
      };
      if (row.content == content.body &&
          row.updatedAt == updatedAt &&
          listEquals(row.media, media)) {
        return null;
      }
      return ChatMessage$User(
        id: row.id,
        sender: row.sender,
        senderId: row.senderId,
        createdAt: row.createdAt,
        updatedAt: updatedAt,
        content: content.body,
        isProtected: row.isProtected,
        media: media,
        payload: row.payload,
      );
    }
    return null;
  }

  @override
  DateTime? sentAtOf(OutgoingPayload payload) => payload.sentAt;

  static ChatMessage$User _user(IChatMessage row) => switch (row) {
    final ChatMessage$User row => row,
    _ => throw ArgumentError.value(row, 'row', 'Not a user message'),
  };

  // [row] with its body as parsed.
  static ChatMessage$User _copyOf(
    ChatMessage$User row, {
    int? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<MediaItem>? media,
  }) => ChatMessage$User.preParsed(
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
