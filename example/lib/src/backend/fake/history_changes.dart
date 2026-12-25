import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:collection/collection.dart' show DeepCollectionEquality;
import 'package:content_assets/content_assets.dart' show MediaKeyContent;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What the chat's server keeps of a change to a message it does not store:
/// one of the history the client shipped with (the bundled comments, the
/// generated rows), which the server numbers by its id.
///
/// A real server keeps every message and changes it in place; the demo's
/// keeps only what was sent through it, so a delete or an edit of the
/// shipped history is kept as this record instead, and the source applies
/// it to the row each time it reads it ([HistoryChanges.apply]).
@immutable
sealed class HistoryChange {
  const HistoryChange();

  /// The message was deleted.
  const factory HistoryChange.deleted() = HistoryChange$Deleted;

  /// The message was edited at [editedAt]: its text is [body] (null keeps
  /// the shipped one), the media items [removedItems] (by their
  /// `MediaItemId` string form) are out of it, and each of [media] (by the
  /// same form, as the client sent it: `OutgoingMediaItemCodec`'s form) is in
  /// the place of the item of its id, or at the end when there is none.
  const factory HistoryChange.revised({
    required DateTime editedAt,
    String? body,
    Set<String> removedItems,
    Map<String, Map<String, Object?>> media,
  }) = HistoryChange$Revised;

  /// This change followed by [next]: a delete wins over anything; a later
  /// revision keeps an earlier text it does not replace, adds its removed
  /// items to the earlier ones and puts its media over theirs.
  HistoryChange then(HistoryChange next) => switch ((this, next)) {
    (HistoryChange$Deleted(), _) ||
    (_, HistoryChange$Deleted()) => const HistoryChange.deleted(),
    (final HistoryChange$Revised earlier, final HistoryChange$Revised later) =>
      HistoryChange.revised(
        editedAt: later.editedAt,
        body: later.body ?? earlier.body,
        removedItems: {
          ...earlier.removedItems,
          ...later.removedItems,
        }.difference({...later.media.keys}),
        media: {
          for (final MapEntry(:key, :value) in {
            ...earlier.media,
            ...later.media,
          }.entries)
            if (!later.removedItems.contains(key) ||
                later.media.containsKey(key))
              key: value,
        },
      ),
  };
}

/// See [HistoryChange.deleted].
final class HistoryChange$Deleted extends HistoryChange {
  /// See [HistoryChange.deleted].
  const HistoryChange$Deleted();

  @override
  bool operator ==(Object other) => other is HistoryChange$Deleted;

  @override
  int get hashCode => (HistoryChange$Deleted).hashCode;

  @override
  String toString() => 'HistoryChange.deleted()';
}

/// See [HistoryChange.revised].
final class HistoryChange$Revised extends HistoryChange {
  /// See [HistoryChange.revised].
  const HistoryChange$Revised({
    required this.editedAt,
    this.body,
    this.removedItems = const {},
    this.media = const {},
  });

  /// When the message was last edited.
  final DateTime editedAt;

  /// The message's text now; null keeps the shipped one.
  final String? body;

  /// The media items out of the message, by their `MediaItemId` string form.
  final Set<String> removedItems;

  /// The media an edit put in the message, by item id.
  final Map<String, Map<String, Object?>> media;

  static const DeepCollectionEquality _mediaEquality = DeepCollectionEquality();

  @override
  bool operator ==(Object other) =>
      other is HistoryChange$Revised &&
      other.editedAt == editedAt &&
      other.body == body &&
      setEquals(other.removedItems, removedItems) &&
      _mediaEquality.equals(other.media, media);

  @override
  int get hashCode => Object.hash(
    editedAt,
    body,
    Object.hashAllUnordered(removedItems),
    _mediaEquality.hash(media),
  );

  // The body is user content: it stays out of logs.
  @override
  String toString() =>
      'HistoryChange.revised($editedAt, ${removedItems.length} removed, '
      '${media.length} items)';
}

/// [HistoryChange] to the map a store keeps, and back.
///
/// ## Format
///
/// One JSON-compatible map:
///
/// | Key | Value |
/// |---|---|
/// | `kind` | `deleted` or `revised` |
/// | `editedAt` | [HistoryChange$Revised.editedAt], microseconds since the epoch, UTC; `revised` only |
/// | `body` | [HistoryChange$Revised.body], a string; left out when null |
/// | `removedItems` | [HistoryChange$Revised.removedItems], a list of strings; left out when empty |
/// | `media` | [HistoryChange$Revised.media], an object of objects by item id; left out when empty |
///
/// A map missing a field, holding a value of the wrong type or an unknown
/// `kind` throws a [FormatException] naming the field.
final class HistoryChangeCodec
    extends Codec<HistoryChange, Map<String, Object?>> {
  /// The codec.
  const HistoryChangeCodec();

  @override
  Converter<HistoryChange, Map<String, Object?>> get encoder =>
      const _ChangeEncoder();

  @override
  Converter<Map<String, Object?>, HistoryChange> get decoder =>
      const _ChangeDecoder();
}

abstract final class _Key {
  static const String kind = 'kind';
  static const String editedAt = 'editedAt';
  static const String body = 'body';
  static const String removedItems = 'removedItems';
  static const String media = 'media';
}

abstract final class _Kind {
  static const String deleted = 'deleted';
  static const String revised = 'revised';
}

final class _ChangeEncoder
    extends Converter<HistoryChange, Map<String, Object?>> {
  const _ChangeEncoder();

  @override
  Map<String, Object?> convert(HistoryChange input) => switch (input) {
    HistoryChange$Deleted() => {_Key.kind: _Kind.deleted},
    HistoryChange$Revised(
      :final editedAt,
      :final body,
      :final removedItems,
      :final media,
    ) =>
      {
        _Key.kind: _Kind.revised,
        _Key.editedAt: editedAt.toUtc().microsecondsSinceEpoch,
        _Key.body: ?body,
        if (removedItems.isNotEmpty)
          _Key.removedItems: removedItems.toList()..sort(),
        if (media.isNotEmpty) _Key.media: media,
      },
  };
}

final class _ChangeDecoder
    extends Converter<Map<String, Object?>, HistoryChange> {
  const _ChangeDecoder();

  @override
  HistoryChange convert(Map<String, Object?> input) =>
      switch (input[_Key.kind]) {
        _Kind.deleted => const HistoryChange.deleted(),
        _Kind.revised => HistoryChange.revised(
          editedAt: switch (input[_Key.editedAt]) {
            final int micros => DateTime.fromMicrosecondsSinceEpoch(
              micros,
              isUtc: true,
            ),
            null => throw const FormatException(
              'History change field "${_Key.editedAt}" is missing',
            ),
            _ => throw const FormatException(
              'History change field "${_Key.editedAt}" is not an int',
            ),
          },
          body: switch (input[_Key.body]) {
            null => null,
            final String body => body,
            _ => throw const FormatException(
              'History change field "${_Key.body}" is not a string',
            ),
          },
          removedItems: switch (input[_Key.removedItems]) {
            null => const {},
            final List<Object?> items => {
              for (final item in items)
                switch (item) {
                  final String id => id,
                  _ => throw const FormatException(
                    'History change field "${_Key.removedItems}" holds a '
                    'non-string',
                  ),
                },
            },
            _ => throw const FormatException(
              'History change field "${_Key.removedItems}" is not a list',
            ),
          },
          media: switch (input[_Key.media]) {
            null => const {},
            final Map<String, Object?> media => {
              for (final MapEntry(:key, :value) in media.entries)
                key: switch (value) {
                  final Map<String, Object?> item => item,
                  _ => throw FormatException(
                    'History change field "${_Key.media}" item $key is not a '
                    'map',
                  ),
                },
            },
            _ => throw const FormatException(
              'History change field "${_Key.media}" is not a map',
            ),
          },
        ),
        null => throw const FormatException(
          'History change field "${_Key.kind}" is missing',
        ),
        final kind => throw FormatException(
          'History change field "${_Key.kind}" is unknown: $kind',
        ),
      };
}

/// The changes the chat's server keeps to the history a source shipped
/// with, by message id: one chat's, live (the server records into it as the
/// user deletes and edits, and a source reads it on every row).
final class HistoryChanges {
  /// The changes [changes] holds, by message id; none unless given.
  HistoryChanges([Map<int, HistoryChange> changes = const {}])
    : _$changes = Map.of(changes);

  final Map<int, HistoryChange> _$changes;

  /// Every change, by message id.
  Map<int, HistoryChange> get all => Map.unmodifiable(_$changes);

  /// Records [change] to the message [id] after any it had
  /// ([HistoryChange.then]).
  void record(int id, HistoryChange change) => _$changes.update(
    id,
    (earlier) => earlier.then(change),
    ifAbsent: () => change,
  );

  /// Whether the message [id] was deleted.
  bool isDeleted(int id) => _$changes[id] is HistoryChange$Deleted;

  /// The first and the last id of `[oldest, newest]` not deleted; null when
  /// every one is.
  ({int oldest, int newest})? keptSpan(int oldest, int newest) {
    var first = oldest;
    while (first <= newest && isDeleted(first)) {
      first++;
    }
    if (first > newest) return null;
    var last = newest;
    while (isDeleted(last)) {
      last--;
    }
    return (oldest: first, newest: last);
  }

  /// [message] as its kept change leaves it: null when it was deleted, its
  /// text, media and edit time replaced when it was revised, as it is
  /// otherwise.
  IChatMessage? apply(IChatMessage message) =>
      switch ((_$changes[message.id], message)) {
        (null, _) => message,
        (HistoryChange$Deleted(), _) => null,
        (final HistoryChange$Revised change, final ChatMessage$User message) =>
          _revised(message, change),
        (HistoryChange$Revised(), _) => message,
      };

  // An item the codec cannot read leaves the shipped one.
  static MediaItem? _itemOf(String id, Map<String, Object?> stored) {
    try {
      final item = const OutgoingMediaItemCodec().decode(stored);
      return switch ((MediaItemId.tryParse(id), item.mediaKey.contentKey)) {
        (final id?, final key?) => item.toMediaItem(id: id, localKey: key),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  static ChatMessage$User _revised(
    ChatMessage$User message,
    HistoryChange$Revised change,
  ) {
    final HistoryChange$Revised(:body, :removedItems) = change;
    final editedAt = change.editedAt.toLocal();
    final edited = {
      for (final MapEntry(:key, :value) in change.media.entries)
        key: ?_itemOf(key, value),
    };
    final shipped = {for (final item in message.media) '${item.id}'};
    final media = [
      for (final item in message.media)
        if (!removedItems.contains('${item.id}')) edited['${item.id}'] ?? item,
      for (final MapEntry(:key, :value) in edited.entries)
        if (!shipped.contains(key)) value,
    ];
    return switch (body) {
      final body? => ChatMessage$User(
        id: message.id,
        sender: message.sender,
        senderId: message.senderId,
        createdAt: message.createdAt,
        updatedAt: editedAt,
        content: body,
        isProtected: message.isProtected,
        media: media,
        payload: message.payload,
      ),
      null => ChatMessage$User.preParsed(
        id: message.id,
        sender: message.sender,
        senderId: message.senderId,
        createdAt: message.createdAt,
        updatedAt: editedAt,
        body: message.body,
        isProtected: message.isProtected,
        media: media,
        payload: message.payload,
      ),
    };
  }
}

/// A message source whose own history (shipped with it, not sent through
/// the chat's server) the server may have changed: it applies [changes] to
/// every row of that history it reads from here on, in the viewport's
/// fetches, the open window and every scan of the chat.
abstract interface class HistoryChangesSource {
  /// Reads [changes] on every row of the shipped history from here on, and
  /// ends the chat's known span at its first and last rows not deleted.
  /// Called once, before the source serves its first read.
  void followHistoryChanges(HistoryChanges changes);
}
