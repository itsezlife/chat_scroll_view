import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show Listenable, listEquals;
import 'package:meta/meta.dart';

/// Which of the chat's media lists an item belongs to: the viewer opened on
/// an item pages through the list of its kind, as a media search filters
/// them.
///
/// | List | Holds |
/// | --- | --- |
/// | [pictures] | photos and videos |
/// | [animations] | GIFs |
/// | [files] | photos, videos and GIFs sent as files |
///
/// A picture sent as a file is a document: the chat's shared media keeps it
/// with the files, not with the photos, so the viewer opened on one pages
/// the chat's picture documents. A file that is no picture is in no list
/// the viewer pages: it opens elsewhere.
enum ChatMediaFilter {
  /// Photos and videos, in one list.
  pictures,

  /// GIFs, a list of their own.
  animations,

  /// Pictures sent as files (`MediaItemKind.file` whose descriptor's form
  /// is a still, a video or an animation), a list of their own.
  files;

  /// The list [item] opens, or null for an item the viewer does not show (a
  /// file that is no picture, a voice note, a sticker): those open
  /// elsewhere. A photo or a video opened once is in none: it is looked at
  /// alone (`ViewOncePictureSurface`).
  static ChatMediaFilter? of(MediaItem item) => switch (item.kind) {
    _ when item.isVeiled => null,
    MediaItemKind.photo || MediaItemKind.video => pictures,
    MediaItemKind.animation => animations,
    MediaItemKind.file when shownAs(item) != null => files,
    _ => null,
  };

  /// Whether [item] is in this list.
  bool admits(MediaItem item) => of(item) == this;

  /// The picture kind the viewer shows [item] as, or null when the viewer
  /// does not show it (it opens elsewhere).
  ///
  /// A photo, a video or a GIF is itself. A file whose content is a picture
  /// (a photo, a video or an animation sent as a file, its descriptor's
  /// form says which) is shown as that picture: a tap on its row opens the
  /// viewer, not the file, on the chat's [files].
  static MediaItemKind? shownAs(MediaItem item) => switch (item.kind) {
    MediaItemKind.photo ||
    MediaItemKind.video ||
    MediaItemKind.animation => item.kind,
    MediaItemKind.file => switch (item.descriptor.mediaForm) {
      MediaForm.still => MediaItemKind.photo,
      MediaForm.video => MediaItemKind.video,
      MediaForm.animatedImage => MediaItemKind.animation,
      _ => null,
    },
    _ => null,
  };
}

/// One picture of the chat, with what the viewer's chrome says about it.
@immutable
final class ChatMediaEntry {
  /// The [item] of the message [messageId].
  const ChatMediaEntry({
    required this.messageId,
    required this.item,
    required this.sender,
    required this.date,
    this.caption,
    this.messageProtected = false,
  });

  /// The engine's id of the message the item is in.
  final int messageId;

  /// The item.
  final MediaItem item;

  /// Who sent the message, as the chrome's title says it.
  final String sender;

  /// When the message was sent.
  final DateTime date;

  /// The message's text, under the picture; null for none.
  final String? caption;

  /// Whether the message itself is protected: the chrome offers no save,
  /// share or forward for it, whatever the chat allows.
  final bool messageProtected;

  /// The item's id, unique in the chat.
  MediaItemId get id => item.id;

  @override
  bool operator ==(Object other) =>
      other is ChatMediaEntry &&
      other.messageId == messageId &&
      other.item == item &&
      other.sender == sender &&
      other.date == date &&
      other.caption == caption &&
      other.messageProtected == messageProtected;

  @override
  int get hashCode =>
      Object.hash(messageId, item, sender, date, caption, messageProtected);

  @override
  String toString() => 'ChatMediaEntry($messageId, ${item.id})';
}

/// The entries of [message], every media item it carries in its order, or
/// none for a message that carries none (a system message). The host's
/// mapping from its message type: the history filters them by list.
typedef ChatMediaEntriesOf =
    List<ChatMediaEntry> Function(IChatMessage message);

/// A run of one of the chat's media lists, oldest first, with the counts
/// of what lies before and after it once they are known.
///
/// The counts are what lets the viewer's index be an item's absolute place
/// in the list: the entry at `i` is at `skippedBefore + i`. A history that
/// answers from what is near before it has read the whole chat (an index
/// still being built) gives a run without them: null is "not known yet",
/// never a guess. A count, when given, is exact.
@immutable
final class ChatMediaSlice {
  /// [entries] with [skippedBefore] entries before them and [skippedAfter]
  /// after; null for a count not known yet.
  const ChatMediaSlice({
    required this.entries,
    required this.skippedBefore,
    required this.skippedAfter,
  }) : assert(
         (skippedBefore ?? 0) >= 0 && (skippedAfter ?? 0) >= 0,
         'Counts are exact.',
       );

  /// The entries, oldest first.
  final List<ChatMediaEntry> entries;

  /// How many entries of the list come before [entries]; null while not
  /// known.
  final int? skippedBefore;

  /// How many come after; null while not known.
  final int? skippedAfter;

  /// Whether both counts are known: the run's place in the list is.
  bool get counted => skippedBefore != null && skippedAfter != null;

  /// How many entries the whole list has, or null while a count is not
  /// known.
  int? get fullCount => switch ((skippedBefore, skippedAfter)) {
    (final before?, final after?) => before + entries.length + after,
    _ => null,
  };

  /// The place in [entries] of the entry [id], or null.
  int? indexOf(MediaItemId id) {
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].id == id) return i;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ChatMediaSlice &&
      other.skippedBefore == skippedBefore &&
      other.skippedAfter == skippedAfter &&
      listEquals(other.entries, entries);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(entries), skippedBefore, skippedAfter);

  @override
  String toString() =>
      'ChatMediaSlice($skippedBefore + ${entries.length} + $skippedAfter)';
}

/// The chat's media lists, read as a media search answers: around an entry,
/// before it and after it, with exact counts.
///
/// A server's filtered search with an offset and a count fits it, and so
/// does a scan of the chat's history held in memory
/// (`ScanningChatMediaHistory`). What is in a list: each media item of the
/// list ([ChatMediaFilter.of]) of every confirmed message (a provisional
/// row is not), in
/// the message's order (an album is flattened), protected messages
/// included; a link preview's media is not.
///
/// Its answers do not wait on the whole chat: a history that has not read
/// all of it answers from what it has near the entry asked about, with the
/// counts it does not know yet left out ([ChatMediaSlice.counted]).
///
/// Listeners hear when the lists changed: an arrival, a removal, a send
/// confirmed, or entries and counts the history learnt since it answered.
/// A reader then asks again for what it shows.
abstract interface class ChatMediaHistory implements Listenable {
  /// The [before] entries before the entry [item] of the message
  /// [messageId], the entry itself, and the [after] entries after it, in the
  /// list [filter] names; null when the entry is not in that list (a
  /// provisional row, a link preview's media, an item of another kind, an
  /// entry removed).
  Future<ChatMediaSlice?> around(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int before,
    int after,
  });

  /// Up to [limit] entries just before the entry [item] of [messageId],
  /// without it; null when the entry is not in the list.
  Future<ChatMediaSlice?> before(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int limit,
  });

  /// Up to [limit] entries just after the entry [item] of [messageId],
  /// without it; null when the entry is not in the list.
  Future<ChatMediaSlice?> after(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int limit,
  });
}
