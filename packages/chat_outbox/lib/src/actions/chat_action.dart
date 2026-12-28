import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_outbox/src/actions/chat_action_policy.dart';
import 'package:chat_outbox/src/edits/pending_action_record.dart';
import 'package:chat_outbox/src/edits/pending_edit.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:content_model/content_model.dart'
    show ChatDeletion, ChatFolder, ChatMute, Reaction, ReactionSetCodec;
import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:meta/meta.dart';

/// A pending action's identity: issued when the action is made, the key
/// every server call of it carries (so the server applies it once), never
/// reused, never containing `:`.
extension type const ActionId(String value) implements String {}

/// What a pending action changes: one message, or the chat itself.
///
/// A message is named as an edit names it ([EditTarget]), so the actions
/// and the edits of one message share its line (`ChatEdits.groupOf`) and
/// keep the order the user made them in.
@immutable
sealed class ActionTarget {
  const ActionTarget._();

  /// The message [message].
  const factory ActionTarget.message(EditTarget message) = ActionTarget$Message;

  /// The chat itself.
  const factory ActionTarget.chat() = ActionTarget$Chat;

  /// The target read back from [key] ([ActionTarget.key]'s form). Throws a
  /// [FormatException] for any other text.
  factory ActionTarget.parse(String key) => switch (key) {
    ActionTarget$Chat._key => const ActionTarget.chat(),
    _ => ActionTarget.message(EditTarget.parse(key)),
  };

  /// The target as one string: the message's `EditTarget.key`, or `chat`.
  /// Stable: journal records and ordering groups carry it.
  String get key;

  /// The target's form.
  ActionTargetForm get form;
}

/// [ActionTarget.message].
final class ActionTarget$Message extends ActionTarget {
  /// See [ActionTarget.message].
  const ActionTarget$Message(this.message) : super._();

  /// The message.
  final EditTarget message;

  @override
  String get key => message.key;

  @override
  ActionTargetForm get form => ActionTargetForm.message;

  @override
  bool operator ==(Object other) =>
      other is ActionTarget$Message && other.message == message;

  @override
  int get hashCode => Object.hash(ActionTarget$Message, message);

  @override
  String toString() => 'ActionTarget.message($message)';
}

/// [ActionTarget.chat].
final class ActionTarget$Chat extends ActionTarget {
  /// See [ActionTarget.chat].
  const ActionTarget$Chat() : super._();

  static const String _key = 'chat';

  @override
  String get key => _key;

  @override
  ActionTargetForm get form => ActionTargetForm.chat;

  @override
  bool operator ==(Object other) => other is ActionTarget$Chat;

  @override
  int get hashCode => (ActionTarget$Chat).hashCode;

  @override
  String toString() => 'ActionTarget.chat()';
}

/// One small change of the user's to a chat or a message, as the action
/// log keeps it (`ChatActions`): its kind, its target and what it sets.
///
/// A delete, a read mark and the reactions read have forms of their own,
/// since the log coalesces and waits by what they hold; so do the
/// reactions on a message and the chat list's commands (mark unread, mute,
/// pin, archive, delete the chat), whose bytes every host reads alike. A
/// cleared history and a draft are a [ChatAction.state]: the whole new
/// state, in the host's bytes.
///
/// | Form | Kind | Payload |
/// | --- | --- | --- |
/// | [ChatAction.delete] | delete | 1 byte: 1 for everyone, 0 for the user |
/// | [ChatAction.readMark] | read mark | 8 bytes: the message's server id, big endian |
/// | [ChatAction.markUnread] | mark unread | 1 byte: 1 marked, 0 the mark off |
/// | [ChatAction.mute] | mute | 8 bytes: the Unix second it ends, big endian; 0 for unmuted |
/// | [ChatAction.pinChat] | pin chat | 1 byte: 1 pinned, 0 unpinned |
/// | [ChatAction.archive] | archive | 1 byte: 1 archived, 0 back to the main list |
/// | [ChatAction.deleteChat] | delete chat | 1 byte: the `ChatDeletion` index |
/// | [ChatAction.pinnedOrder] | pinned order | UTF-8 JSON `{"folder": int, "chats": [string]}` |
/// | [ChatAction.reactions] | reaction | the whole set, `ReactionSetCodec`'s bytes |
/// | [ChatAction.readReactions] | read reactions | UTF-8 JSON `{"messages": [int]}`, ascending |
/// | [ChatAction.readAllReactions] | read all reactions | none (0 bytes) |
/// | [ChatAction.state] | clear history, draft | the host's bytes |
@immutable
sealed class ChatAction {
  const ChatAction._();

  /// A delete of [message]: for everyone, or for the user alone.
  const factory ChatAction.delete(
    EditTarget message, {
    required bool forEveryone,
  }) = ChatAction$Delete;

  /// The user's reactions on [message] are now [reactions], the whole set
  /// in the order chosen; empty for none. Put with the set the server holds
  /// as its base, which a refusal goes back to.
  factory ChatAction.reactions(EditTarget message, List<Reaction> reactions) =
      ChatAction$Reactions;

  /// The user saw the reactions on [messages] (their server ids; not
  /// empty). Names messages, not a mark: the reactions on an older message
  /// not seen yet stay unread.
  factory ChatAction.readReactions(Set<int> messages) =
      ChatAction$ReadReactions;

  /// The user marked every reaction in the chat as seen. Takes the place of
  /// the [ChatAction.readReactions] of its chat that have not gone out.
  const factory ChatAction.readAllReactions() = ChatAction$ReadAllReactions;

  /// The chat read up to the message [upTo] (by its server id).
  const factory ChatAction.readMark(int upTo) = ChatAction$ReadMark;

  /// The chat marked [unread] by hand, or the mark taken off.
  const factory ChatAction.markUnread({required bool unread}) =
      ChatAction$MarkUnread;

  /// The chat's notifications as [mute] sets them.
  const factory ChatAction.mute(ChatMute mute) = ChatAction$Mute;

  /// The chat [pinned] to the top of the list (above the pinned ones), or
  /// unpinned.
  const factory ChatAction.pinChat({required bool pinned}) = ChatAction$PinChat;

  /// The chat moved to the archive ([archived]), or back to the main list.
  const factory ChatAction.archive({required bool archived}) =
      ChatAction$Archive;

  /// The chat deleted from the user's list, as [how] says.
  const factory ChatAction.deleteChat(ChatDeletion how) = ChatAction$DeleteChat;

  /// [folder]'s pinned chats in the order of [chats] (their ids). Put in
  /// the log under the host's id for the folder, not a chat's: one order
  /// per folder, the latest winning.
  factory ChatAction.pinnedOrder(ChatFolder folder, List<String> chats) =
      ChatAction$PinnedOrder;

  /// The new state [value] (the host's bytes, copied) of a [kind] that has
  /// no form of its own ([PendingActionKind.clearHistory], `draft`) on
  /// [target]. Throws an [ArgumentError] for another kind, or a
  /// target of the wrong form ([ChatActionPolicy.ruleOf]).
  factory ChatAction.state(
    PendingActionKind kind,
    ActionTarget target,
    Uint8List value,
  ) = ChatAction$State;

  /// The action read back from a journal record's [kind], [target] and
  /// [payload] ([payload]'s form). Throws a [FormatException] for a record
  /// it cannot read.
  factory ChatAction.decode(
    PendingActionKind kind,
    String target,
    Uint8List payload,
  ) {
    final at = ActionTarget.parse(target);
    return switch ((kind, at)) {
      (PendingActionKind.delete, ActionTarget$Message(:final message)) =>
        ChatAction.delete(
          message,
          forEveryone: switch (payload) {
            [1] => true,
            [0] => false,
            _ => throw const FormatException('A delete payload is 0 or 1'),
          },
        ),
      (PendingActionKind.readMark, ActionTarget$Chat())
          when payload.length == 8 =>
        ChatAction.readMark(ByteData.sublistView(payload).getInt64(0)),
      (PendingActionKind.markUnread, ActionTarget$Chat()) =>
        ChatAction.markUnread(unread: _flag(payload, 'mark unread')),
      (PendingActionKind.mute, ActionTarget$Chat()) when payload.length == 8 =>
        ChatAction.mute(switch (ByteData.sublistView(payload).getInt64(0)) {
          0 => const ChatMute.off(),
          final seconds => ChatMute.until(
            DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true),
          ),
        }),
      (PendingActionKind.pinChat, ActionTarget$Chat()) => ChatAction.pinChat(
        pinned: _flag(payload, 'pin chat'),
      ),
      (PendingActionKind.archive, ActionTarget$Chat()) => ChatAction.archive(
        archived: _flag(payload, 'archive'),
      ),
      (PendingActionKind.reaction, ActionTarget$Message(:final message)) =>
        ChatAction.reactions(message, const ReactionSetCodec().decode(payload)),
      (PendingActionKind.readReactions, ActionTarget$Chat()) =>
        ChatAction$ReadReactions._decode(payload),
      (PendingActionKind.readAllReactions, ActionTarget$Chat())
          when payload.isEmpty =>
        const ChatAction.readAllReactions(),
      (PendingActionKind.pinnedOrder, ActionTarget$Chat()) =>
        ChatAction$PinnedOrder._decode(payload),
      (PendingActionKind.deleteChat, ActionTarget$Chat()) => switch (payload) {
        [final index] when index < ChatDeletion.values.length =>
          ChatAction.deleteChat(ChatDeletion.values[index]),
        _ => throw const FormatException(
          'A delete chat payload is one ChatDeletion index',
        ),
      },
      _ => switch (ChatAction$State._problemOf(kind, at)) {
        final problem? => throw FormatException(
          'Not a pending action: $problem',
          target,
        ),
        null => ChatAction.state(kind, at, payload),
      },
    };
  }

  static bool _flag(Uint8List payload, String kind) => switch (payload) {
    [1] => true,
    [0] => false,
    _ => throw FormatException('A $kind payload is 0 or 1'),
  };

  /// The kind.
  PendingActionKind get kind;

  /// What it changes.
  ActionTarget get target;

  /// The bytes a journal record carries ([ChatAction.decode] reads them).
  Uint8List get payload;
}

/// [ChatAction.delete].
final class ChatAction$Delete extends ChatAction {
  /// See [ChatAction.delete].
  const ChatAction$Delete(this.message, {required this.forEveryone})
    : super._();

  /// The message.
  final EditTarget message;

  /// Whether every member loses it, or the user alone.
  final bool forEveryone;

  @override
  PendingActionKind get kind => PendingActionKind.delete;

  @override
  ActionTarget get target => ActionTarget.message(message);

  @override
  Uint8List get payload => Uint8List.fromList([if (forEveryone) 1 else 0]);

  @override
  bool operator ==(Object other) =>
      other is ChatAction$Delete &&
      other.message == message &&
      other.forEveryone == forEveryone;

  @override
  int get hashCode => Object.hash(ChatAction$Delete, message, forEveryone);

  @override
  String toString() => 'ChatAction.delete($message, forEveryone: $forEveryone)';
}

/// [ChatAction.readMark].
final class ChatAction$ReadMark extends ChatAction {
  /// See [ChatAction.readMark].
  const ChatAction$ReadMark(this.upTo) : super._();

  /// The server id of the newest message read.
  final int upTo;

  @override
  PendingActionKind get kind => PendingActionKind.readMark;

  @override
  ActionTarget get target => const ActionTarget.chat();

  @override
  Uint8List get payload =>
      (ByteData(8)..setInt64(0, upTo)).buffer.asUint8List();

  @override
  bool operator ==(Object other) =>
      other is ChatAction$ReadMark && other.upTo == upTo;

  @override
  int get hashCode => Object.hash(ChatAction$ReadMark, upTo);

  @override
  String toString() => 'ChatAction.readMark($upTo)';
}

/// A chat-level action whose payload is one flag byte.
sealed class _ChatFlagAction extends ChatAction {
  const _ChatFlagAction({required bool on}) : _on = on, super._();

  final bool _on;

  @override
  ActionTarget get target => const ActionTarget.chat();

  @override
  Uint8List get payload => Uint8List.fromList([if (_on) 1 else 0]);

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is _ChatFlagAction &&
      other._on == _on;

  @override
  int get hashCode => Object.hash(runtimeType, _on);
}

/// [ChatAction.markUnread].
final class ChatAction$MarkUnread extends _ChatFlagAction {
  /// See [ChatAction.markUnread].
  const ChatAction$MarkUnread({required bool unread}) : super(on: unread);

  /// Whether the chat is marked unread.
  bool get unread => _on;

  @override
  PendingActionKind get kind => PendingActionKind.markUnread;

  @override
  String toString() => 'ChatAction.markUnread(unread: $unread)';
}

/// [ChatAction.pinChat].
final class ChatAction$PinChat extends _ChatFlagAction {
  /// See [ChatAction.pinChat].
  const ChatAction$PinChat({required bool pinned}) : super(on: pinned);

  /// Whether the chat is pinned.
  bool get pinned => _on;

  @override
  PendingActionKind get kind => PendingActionKind.pinChat;

  @override
  String toString() => 'ChatAction.pinChat(pinned: $pinned)';
}

/// [ChatAction.archive].
final class ChatAction$Archive extends _ChatFlagAction {
  /// See [ChatAction.archive].
  const ChatAction$Archive({required bool archived}) : super(on: archived);

  /// Whether the chat is in the archive.
  bool get archived => _on;

  @override
  PendingActionKind get kind => PendingActionKind.archive;

  @override
  String toString() => 'ChatAction.archive(archived: $archived)';
}

/// [ChatAction.mute].
final class ChatAction$Mute extends ChatAction {
  /// See [ChatAction.mute].
  const ChatAction$Mute(this.mute) : super._();

  /// The chat's notifications from now on.
  final ChatMute mute;

  @override
  PendingActionKind get kind => PendingActionKind.mute;

  @override
  ActionTarget get target => const ActionTarget.chat();

  @override
  Uint8List get payload =>
      (ByteData(8)..setInt64(0, switch (mute.until) {
            final until? => until.millisecondsSinceEpoch ~/ 1000,
            null => 0,
          }))
          .buffer
          .asUint8List();

  @override
  bool operator ==(Object other) =>
      other is ChatAction$Mute && other.mute == mute;

  @override
  int get hashCode => Object.hash(ChatAction$Mute, mute);

  @override
  String toString() => 'ChatAction.mute($mute)';
}

/// [ChatAction.deleteChat].
final class ChatAction$DeleteChat extends ChatAction {
  /// See [ChatAction.deleteChat].
  const ChatAction$DeleteChat(this.how) : super._();

  /// What goes: the history for the user or for everyone, or the user
  /// leaves.
  final ChatDeletion how;

  @override
  PendingActionKind get kind => PendingActionKind.deleteChat;

  @override
  ActionTarget get target => const ActionTarget.chat();

  @override
  Uint8List get payload => Uint8List.fromList([how.index]);

  @override
  bool operator ==(Object other) =>
      other is ChatAction$DeleteChat && other.how == how;

  @override
  int get hashCode => Object.hash(ChatAction$DeleteChat, how);

  @override
  String toString() => 'ChatAction.deleteChat(${how.name})';
}

/// [ChatAction.pinnedOrder].
final class ChatAction$PinnedOrder extends ChatAction {
  /// See [ChatAction.pinnedOrder].
  ChatAction$PinnedOrder(this.folder, List<String> chats)
    : chats = List.unmodifiable(chats),
      super._();

  static ChatAction$PinnedOrder _decode(Uint8List payload) {
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(payload));
    } on FormatException catch (error) {
      throw FormatException('A pinned order payload is UTF-8 JSON', error);
    }
    return switch (json) {
      {'folder': final int folder, 'chats': final List<Object?> chats}
          when chats.every((chat) => chat is String) =>
        ChatAction$PinnedOrder(ChatFolder(folder), [
          for (final chat in chats)
            if (chat case final String id) id,
        ]),
      _ => throw const FormatException(
        'A pinned order payload is {"folder": int, "chats": [string]}',
      ),
    };
  }

  /// The folder.
  final ChatFolder folder;

  /// Its pinned chats' ids, in order.
  final List<String> chats;

  @override
  PendingActionKind get kind => PendingActionKind.pinnedOrder;

  @override
  ActionTarget get target => const ActionTarget.chat();

  @override
  Uint8List get payload =>
      utf8.encode(jsonEncode({'folder': folder.value, 'chats': chats}));

  @override
  bool operator ==(Object other) =>
      other is ChatAction$PinnedOrder &&
      other.folder == folder &&
      listEquals(other.chats, chats);

  @override
  int get hashCode =>
      Object.hash(ChatAction$PinnedOrder, folder, Object.hashAll(chats));

  @override
  String toString() =>
      'ChatAction.pinnedOrder(${folder.value}, ${chats.length} chats)';
}

/// [ChatAction.reactions].
final class ChatAction$Reactions extends ChatAction {
  /// See [ChatAction.reactions]. A repeated reaction keeps its first place.
  ChatAction$Reactions(this.message, List<Reaction> reactions)
    : reactions = List.unmodifiable({...reactions}),
      super._();

  /// The message.
  final EditTarget message;

  /// The user's reactions on it, in the order chosen; unmodifiable.
  final List<Reaction> reactions;

  @override
  PendingActionKind get kind => PendingActionKind.reaction;

  @override
  ActionTarget get target => ActionTarget.message(message);

  @override
  Uint8List get payload => const ReactionSetCodec().encode(reactions);

  @override
  bool operator ==(Object other) =>
      other is ChatAction$Reactions &&
      other.message == message &&
      listEquals(other.reactions, reactions);

  @override
  int get hashCode =>
      Object.hash(ChatAction$Reactions, message, Object.hashAll(reactions));

  // What the user chose is theirs.
  @override
  String toString() =>
      'ChatAction.reactions($message, ${reactions.length} reactions)';
}

/// [ChatAction.readReactions].
final class ChatAction$ReadReactions extends ChatAction {
  /// See [ChatAction.readReactions]. Throws an [ArgumentError] for no
  /// messages.
  ChatAction$ReadReactions(Set<int> messages)
    : messages = Set.unmodifiable(messages),
      super._() {
    if (messages.isEmpty) {
      throw ArgumentError.value(messages, 'messages', 'names no message');
    }
  }

  static ChatAction$ReadReactions _decode(Uint8List payload) =>
      switch (jsonDecode(utf8.decode(payload))) {
        {_messagesKey: final List<Object?> messages}
            when messages.isNotEmpty && messages.every((id) => id is int) =>
          ChatAction$ReadReactions(messages.cast<int>().toSet()),
        _ => throw const FormatException(
          'A read reactions payload is {"messages": [int]}, not empty',
        ),
      };

  static const String _messagesKey = 'messages';

  /// The server ids of the messages; unmodifiable, in no order.
  final Set<int> messages;

  @override
  PendingActionKind get kind => PendingActionKind.readReactions;

  @override
  ActionTarget get target => const ActionTarget.chat();

  @override
  Uint8List get payload =>
      utf8.encode(jsonEncode({_messagesKey: messages.toList()..sort()}));

  @override
  bool operator ==(Object other) =>
      other is ChatAction$ReadReactions && setEquals(other.messages, messages);

  @override
  int get hashCode =>
      Object.hash(ChatAction$ReadReactions, Object.hashAllUnordered(messages));

  @override
  String toString() => 'ChatAction.readReactions(${messages.length} messages)';
}

/// [ChatAction.readAllReactions].
final class ChatAction$ReadAllReactions extends ChatAction {
  /// See [ChatAction.readAllReactions].
  const ChatAction$ReadAllReactions() : super._();

  @override
  PendingActionKind get kind => PendingActionKind.readAllReactions;

  @override
  ActionTarget get target => const ActionTarget.chat();

  @override
  Uint8List get payload => Uint8List(0);

  @override
  bool operator ==(Object other) => other is ChatAction$ReadAllReactions;

  @override
  int get hashCode => (ChatAction$ReadAllReactions).hashCode;

  @override
  String toString() => 'ChatAction.readAllReactions()';
}

/// [ChatAction.state].
final class ChatAction$State extends ChatAction {
  /// See [ChatAction.state].
  ChatAction$State(this.kind, this.target, Uint8List value)
    : value = Uint8List.fromList(value).asUnmodifiableView(),
      super._() {
    if (_problemOf(kind, target) case final problem?) {
      throw ArgumentError.value(kind, 'kind', problem);
    }
  }

  // Why [kind] on [target] is not a state action, or null when it is.
  static String? _problemOf(PendingActionKind kind, ActionTarget target) =>
      switch (kind) {
        PendingActionKind.edit ||
        PendingActionKind.delete ||
        PendingActionKind.readMark ||
        PendingActionKind.markUnread ||
        PendingActionKind.mute ||
        PendingActionKind.pinChat ||
        PendingActionKind.archive ||
        PendingActionKind.deleteChat ||
        PendingActionKind.pinnedOrder ||
        PendingActionKind.reaction ||
        PendingActionKind.readReactions ||
        PendingActionKind.readAllReactions =>
          '${kind.name} has a form of its own',
        _ when const ChatActionPolicy().ruleOf(kind).target != target.form =>
          '$target is not a target of ${kind.name}',
        _ => null,
      };

  @override
  final PendingActionKind kind;

  @override
  final ActionTarget target;

  /// The host's bytes of the new state.
  final Uint8List value;

  @override
  Uint8List get payload => value;

  @override
  bool operator ==(Object other) =>
      other is ChatAction$State &&
      other.kind == kind &&
      other.target == target &&
      listEquals(other.value, value);

  @override
  int get hashCode =>
      Object.hash(ChatAction$State, kind, target, Object.hashAll(value));

  // The value is the user's.
  @override
  String toString() =>
      'ChatAction.state(${kind.name}, $target, ${value.length} B)';
}

/// An action the server has not confirmed: [action] in [chatId] under
/// [id], and, for a kind that reverts on a refusal, the state the target
/// goes back to ([base]).
@immutable
final class PendingAction {
  /// Action [id] in [chatId].
  const PendingAction({
    required this.chatId,
    required this.id,
    required this.action,
    this.base,
  });

  /// The chat.
  final ChatId chatId;

  /// Its identity, the key of its server calls.
  final ActionId id;

  /// The change.
  final ChatAction action;

  /// What the target shows again when the server refuses the change (a
  /// kind whose rule reverts): the state the server holds. Null for a kind
  /// that drops.
  final ChatAction? base;

  /// This action with [base] in place of its own.
  PendingAction withBase(ChatAction? base) =>
      PendingAction(chatId: chatId, id: id, action: action, base: base);

  @override
  bool operator ==(Object other) =>
      other is PendingAction &&
      other.chatId == chatId &&
      other.id == id &&
      other.action == action &&
      other.base == base;

  @override
  int get hashCode => Object.hash(chatId, id, action, base);

  @override
  String toString() => 'PendingAction($chatId, $id, $action)';
}

/// How a pending action ended, as the host's `onSettled` hears it.
@immutable
sealed class ActionSettlement {
  const ActionSettlement._(this.pending);

  /// The server applied it.
  const factory ActionSettlement.applied(PendingAction pending) =
      ActionSettlement$Applied;

  /// The server refused it with [code] (the sender's). [revert]: the kind
  /// goes back ([PendingAction.base]); otherwise it is dropped silently and
  /// the host shows nothing.
  const factory ActionSettlement.rejected(
    PendingAction pending,
    String code, {
    required bool revert,
  }) = ActionSettlement$Rejected;

  /// It never reached the server: its message is gone (a send cancelled
  /// before the server had it), or a delete of its message took its
  /// place. Nothing to show.
  const factory ActionSettlement.dropped(PendingAction pending) =
      ActionSettlement$Dropped;

  /// The action.
  final PendingAction pending;
}

/// [ActionSettlement.applied].
final class ActionSettlement$Applied extends ActionSettlement {
  /// See [ActionSettlement.applied].
  const ActionSettlement$Applied(super.pending) : super._();
}

/// [ActionSettlement.rejected].
final class ActionSettlement$Rejected extends ActionSettlement {
  /// See [ActionSettlement.rejected].
  const ActionSettlement$Rejected(
    super.pending,
    this.code, {
    required this.revert,
  }) : super._();

  /// The sender's code for the refusal.
  final String code;

  /// Whether the target goes back to [PendingAction.base].
  final bool revert;
}

/// [ActionSettlement.dropped].
final class ActionSettlement$Dropped extends ActionSettlement {
  /// See [ActionSettlement.dropped].
  const ActionSettlement$Dropped(super.pending) : super._();
}
