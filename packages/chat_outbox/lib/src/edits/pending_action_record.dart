/// One pending action of a chat as its publish job's payload carries it:
/// the journal record of a user's change the server has not confirmed.
///
/// ## Format (versions 1 to 6)
///
/// UTF-8 JSON, one object:
///
/// | Key | Type | Meaning |
/// | --- | --- | --- |
/// | `v` | int | the format version: the kind's [PendingActionKind.since] (`1` for an edit, `3` for `markUnread` and `deleteChat`, `4` for `pinnedOrder`, `6` for `readReactions` and `readAllReactions`, `2` for every other kind), or `5` for a record with an `after` |
/// | `kind` | string | the action's kind ([PendingActionKind.name]); a version holds the kinds of its own and earlier versions (version 1 holds `edit` alone) |
/// | `chat` | string | the chat's id |
/// | `target` | string | what the action changes, in the kind's form (a message: `EditTarget.key`; the chat itself: `chat`) |
/// | `id` | string | the action's id, its server calls' key; no `:` |
/// | `payload` | string | the host's bytes of the change, base64 |
/// | `base` | string or absent | the host's bytes of what the target goes back to when the server refuses the change, base64 |
/// | `after` | string or absent | edits only, from version 5: the id of the edit this one builds on, refused with it |
///
/// The record lives in the transfer engine's journal, which is never a
/// cache: a record that does not decode is reported and its job left alone,
/// never dropped. A later version adds keys or kinds with a new `v`:
/// version 2 added every kind but `edit` (an edit is still written as
/// version 1, so a build that knew edits alone reads it); version 3 added
/// `markUnread` and `deleteChat`, so a build of version 2 refuses them by
/// their version; version 4 added `pinnedOrder` the same way; version 5 added
/// `after`, so an older build never sends an edit apart from the one it builds
/// on; version 6 added `readReactions` and `readAllReactions`. Any other record
/// is written at its kind's version, so a build that knew the kind reads it.
/// This decoder refuses any other `v`, a kind
/// its version does not hold, a missing or mistyped key, an unknown kind
/// and bad base64, each with a [FormatException] naming the field.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:meta/meta.dart';

/// The kinds of pending action. Closed: a kind is added with its rule
/// (`ChatActionPolicy`) and a new record version.
///
/// | Kind | Target | Since |
/// | --- | --- | --- |
/// | [edit] | a message | version 1 (`ChatEdits`) |
/// | [delete], [reaction] | a message | version 2 (`ChatActions`) |
/// | [readMark], [clearHistory], [mute], [archive], [pinChat], [draft] | the chat | version 2 (`ChatActions`) |
/// | [markUnread], [deleteChat] | the chat | version 3 (`ChatActions`) |
/// | [pinnedOrder] | the chat list's folder (the host's id for it) | version 4 (`ChatActions`) |
/// | [readReactions], [readAllReactions] | the chat | version 6 (`ChatActions`) |
enum PendingActionKind {
  /// An edit of a message (`ChatEdits`).
  edit,

  /// A delete of a message, for the user or for everyone.
  delete,

  /// The chat read up to a message.
  readMark,

  /// The user's reactions on a message, the whole set.
  reaction,

  /// The chat's history cleared up to a message.
  clearHistory,

  /// The chat's notifications muted or back on.
  mute,

  /// The chat moved to or out of the archive.
  archive,

  /// The chat pinned to or unpinned from the top of the chat list.
  pinChat,

  /// The chat's unsent draft, synced to the user's other clients.
  draft,

  /// The chat marked unread by hand, or the mark taken off.
  markUnread,

  /// The chat deleted from the user's list: its history for the user or
  /// for everyone, or the user leaving it.
  deleteChat,

  /// A folder's pinned chats put in a new order by hand.
  pinnedOrder,

  /// The reactions on some of the user's messages seen: which messages.
  readReactions,

  /// Every reaction in the chat marked as seen.
  readAllReactions;

  /// The record version that added this kind, and that a record of it is
  /// written at.
  int get since => switch (this) {
    edit => PendingActionRecordCodec.version,
    markUnread || deleteChat => PendingActionRecordCodec.chatListVersion,
    pinnedOrder => PendingActionRecordCodec.pinnedOrderVersion,
    readReactions ||
    readAllReactions => PendingActionRecordCodec.reactionsReadVersion,
    _ => PendingActionRecordCodec.actionsVersion,
  };
}

/// One pending action as its journal holds it.
@immutable
final class PendingActionRecord {
  /// A record; [payload] and [base] are copied. Only an edit has an
  /// [after].
  PendingActionRecord({
    required this.kind,
    required this.chatId,
    required this.target,
    required this.id,
    required Uint8List payload,
    Uint8List? base,
    this.after,
  }) : assert(
         after == null || kind == PendingActionKind.edit,
         'Only an edit builds on another action.',
       ),
       payload = Uint8List.fromList(payload).asUnmodifiableView(),
       base = switch (base) {
         final base? => Uint8List.fromList(base).asUnmodifiableView(),
         null => null,
       };

  /// The action's kind.
  final PendingActionKind kind;

  /// The chat it belongs to.
  final ChatId chatId;

  /// What it changes, in its kind's form.
  final String target;

  /// Its id: the key of its server calls.
  final String id;

  /// The host's bytes of the change.
  final Uint8List payload;

  /// The host's bytes of what the target goes back to, if the kind reverts.
  final Uint8List? base;

  /// The id of the edit this one builds on: refused, it takes this one with
  /// it. Null for an action that stands alone.
  final String? after;

  @override
  bool operator ==(Object other) =>
      other is PendingActionRecord &&
      other.kind == kind &&
      other.chatId == chatId &&
      other.target == target &&
      other.id == id &&
      listEquals(other.payload, payload) &&
      listEquals(other.base, base) &&
      other.after == after;

  @override
  int get hashCode => Object.hash(
    kind,
    chatId,
    target,
    id,
    Object.hashAll(payload),
    Object.hashAll(base ?? const <int>[]),
    after,
  );

  // The payload and the base are the user's content: their lengths only.
  @override
  String toString() =>
      'PendingActionRecord(${kind.name}, $chatId, $target, $id, '
      '${payload.length} B, ${base?.length} B base)';
}

/// [PendingActionRecord] to its journal bytes and back; see the library
/// docs for the format.
final class PendingActionRecordCodec
    extends Codec<PendingActionRecord, Uint8List> {
  /// The codec.
  const PendingActionRecordCodec();

  /// The format version this codec writes for an edit, the first one.
  static const int version = 1;

  /// The format version this codec writes for the kinds version 2 added.
  static const int actionsVersion = 2;

  /// The format version this codec writes for the kinds version 3 added
  /// (`markUnread`, `deleteChat`).
  static const int chatListVersion = 3;

  /// The format version this codec writes for the kind version 4 added
  /// (`pinnedOrder`).
  static const int pinnedOrderVersion = 4;

  /// The format version this codec writes for an edit that builds on
  /// another ([PendingActionRecord.after]).
  static const int dependentEditVersion = 5;

  /// The format version this codec writes for the kinds version 6 added
  /// (`readReactions`, `readAllReactions`), the newest it reads.
  static const int reactionsReadVersion = 6;

  @override
  Converter<PendingActionRecord, Uint8List> get encoder => const _Encoder();

  @override
  Converter<Uint8List, PendingActionRecord> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String version = 'v';
  static const String kind = 'kind';
  static const String chat = 'chat';
  static const String target = 'target';
  static const String id = 'id';
  static const String payload = 'payload';
  static const String base = 'base';
  static const String after = 'after';
}

final class _Encoder extends Converter<PendingActionRecord, Uint8List> {
  const _Encoder();

  @override
  Uint8List convert(PendingActionRecord input) => utf8.encode(
    jsonEncode({
      _Key.version: switch (input.after) {
        null => input.kind.since,
        _ => PendingActionRecordCodec.dependentEditVersion,
      },
      _Key.kind: input.kind.name,
      _Key.chat: '${input.chatId}',
      _Key.target: input.target,
      _Key.id: input.id,
      _Key.payload: base64.encode(input.payload),
      if (input.base case final base?) _Key.base: base64.encode(base),
      _Key.after: ?input.after,
    }),
  );
}

final class _Decoder extends Converter<Uint8List, PendingActionRecord> {
  const _Decoder();

  @override
  PendingActionRecord convert(Uint8List input) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(input));
    } on FormatException catch (error) {
      throw FormatException('A pending action is not UTF-8 JSON', error.source);
    }
    final json = switch (decoded) {
      final Map<String, Object?> map => map,
      _ => throw const FormatException('A pending action is a JSON object'),
    };
    final version = _int(json, _Key.version);
    if (version < PendingActionRecordCodec.version ||
        version > PendingActionRecordCodec.reactionsReadVersion) {
      throw FormatException('Unknown pending action version', version);
    }
    final kindName = _string(json, _Key.kind);
    final kind =
        PendingActionKind.values.asNameMap()[kindName] ??
        (throw FormatException('Unknown pending action "kind"', kindName));
    if (version == PendingActionRecordCodec.version &&
        kind != PendingActionKind.edit) {
      throw FormatException(
        'A version 1 pending action "kind" is edit alone',
        kindName,
      );
    }
    if (kind.since > version) {
      throw FormatException(
        'A version $version pending action does not hold "kind"',
        kindName,
      );
    }
    final id = _string(json, _Key.id);
    if (id.isEmpty || id.contains(':')) {
      throw FormatException('A pending action "id" is empty or holds ":"', id);
    }
    final after = json.containsKey(_Key.after)
        ? _string(json, _Key.after)
        : null;
    if (after != null &&
        (kind != PendingActionKind.edit ||
            version < PendingActionRecordCodec.dependentEditVersion)) {
      throw FormatException(
        'A version $version ${kind.name} does not hold "after"',
        after,
      );
    }
    return PendingActionRecord(
      kind: kind,
      chatId: ChatId(_string(json, _Key.chat)),
      target: _string(json, _Key.target),
      id: id,
      payload: _bytes(json, _Key.payload),
      base: json.containsKey(_Key.base) ? _bytes(json, _Key.base) : null,
      after: after,
    );
  }

  static int _int(Map<String, Object?> json, String key) => switch (json[key]) {
    final int value => value,
    final value => throw FormatException(
      'A pending action needs an int "$key"',
      value,
    ),
  };

  static String _string(Map<String, Object?> json, String key) =>
      switch (json[key]) {
        final String value => value,
        final value => throw FormatException(
          'A pending action needs a string "$key"',
          value,
        ),
      };

  static Uint8List _bytes(Map<String, Object?> json, String key) {
    final text = _string(json, key);
    try {
      return base64.decode(text);
    } on FormatException {
      throw FormatException('A pending action\'s "$key" is not base64', text);
    }
  }
}
