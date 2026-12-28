import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:collection/collection.dart' show MapEquality;
import 'package:meta/meta.dart';

/// What a server says of one chat beside its messages and its place in the
/// list.
@immutable
final class ChatFacts {
  /// The facts of a chat; one the server does not tell is left out.
  const ChatFacts({
    this.rights,
    this.slowMode,
    this.memberCount,
    this.documents = const {},
  });

  /// What the user may do in it; null where the server tells it with the
  /// chat's summary, or not at all.
  final ChatRights? rights;

  /// How long a member waits between two sends; null outside slow mode.
  final Duration? slowMode;

  /// How many members it has (subscribers, of a channel); null for a chat of
  /// two, and where the server does not say.
  final int? memberCount;

  /// The documents its messages name, by the id they name them with.
  final Map<String, ChatDocument> documents;

  /// These facts with [rights] in place of what they say of them.
  ChatFacts withRights(ChatRights rights) => ChatFacts(
    rights: rights,
    slowMode: slowMode,
    memberCount: memberCount,
    documents: documents,
  );

  static const MapEquality<String, ChatDocument> _documentsEquality =
      MapEquality();

  @override
  bool operator ==(Object other) =>
      other is ChatFacts &&
      other.rights == rights &&
      other.slowMode == slowMode &&
      other.memberCount == memberCount &&
      _documentsEquality.equals(other.documents, documents);

  @override
  int get hashCode => Object.hash(
    rights,
    slowMode,
    memberCount,
    _documentsEquality.hash(documents),
  );

  @override
  String toString() =>
      'ChatFacts($rights, slowMode: $slowMode, memberCount: $memberCount, '
      'documents: ${documents.keys.join(', ')})';
}
