import 'package:chat_ui/src/media_viewer/chat_media_history.dart';
import 'package:content_model/content_model.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_ui/mpx_ui.dart' show GalleryGroup;

/// {@template chat_media_gallery_state_entity}
/// What a [ChatMediaGalleryState] carries: the run of the chat's media list
/// the gallery holds, with the counts around it once they are known, or the
/// message's own pictures when it pages alone, or the entry opened alone
/// while its place in the list is being found.
/// {@endtemplate}
class ChatMediaGalleryStateEntity extends Equatable {
  /// {@macro chat_media_gallery_state_entity}
  const ChatMediaGalleryStateEntity({
    required this.chatId,
    required this.anchor,
    this.entries = const [],
    this.skippedBefore = 0,
    this.skippedAfter = 0,
    this.paging = false,
    this.finding = false,
    this.shownRemoved = false,
  });

  /// Identity — the chat.
  final String chatId;

  /// Identity — the entry the viewer opened on.
  final ChatMediaEntry anchor;

  /// The entries held, oldest first: a run of the chat's list while
  /// [paging], the entry opened alone while [finding], else the message's
  /// own pictures.
  final List<ChatMediaEntry> entries;

  /// How many entries of the list come before [entries]; exact, or null
  /// while the history does not know it yet.
  final int? skippedBefore;

  /// How many come after; exact, or null while not known.
  final int? skippedAfter;

  /// Whether [entries] are a run of the chat's list; false while the
  /// gallery pages the message alone (a message on its way, a link
  /// preview's media, a list that failed or has no place for it) or is
  /// still [finding].
  final bool paging;

  /// Whether the gallery holds the entry opened alone while the chat's list
  /// is asked where it stands: the viewer is open on it, and no counter
  /// shows.
  final bool finding;

  /// Whether the entry the viewer shows left the chat (its message was
  /// deleted): the viewer closes.
  final bool shownRemoved;

  /// Whether the "N of M" counter can show: the count is the list's, both
  /// sides known, or the message's own when it pages alone. Not while
  /// [finding], nor while a side of the list is not counted yet.
  bool get counted =>
      !finding && (!paging || (skippedBefore != null && skippedAfter != null));

  // The gallery index of the first entry held: its place in the list once
  // the count before it is known, else 0 (indexes then run from the first
  // entry held, and move when older ones or the count arrive).
  int get _first => skippedBefore ?? 0;

  /// How many items the gallery has: the whole list while paging and
  /// counted, else what is known of it.
  int get count => _first + entries.length + (skippedAfter ?? 0);

  /// The gallery index of the entry [id], or null when it is not held.
  int? indexOf(MediaItemId id) {
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].id == id) return _first + i;
    }
    return null;
  }

  /// The gallery index of the entry the viewer opened on; 0 when it is no
  /// longer held.
  int get anchorIndex => indexOf(anchor.id) ?? 0;

  /// The entry at the gallery [index], or null while it is not loaded.
  ChatMediaEntry? entryAt(int index) {
    final local = index - _first;
    if (local < 0 || local >= entries.length) return null;
    return entries[local];
  }

  /// The gallery indexes of the held entries of the message the entry at
  /// [index] is in, or null when it is not loaded: an album, for the
  /// viewer's strip. Only held entries count; a window edge inside an album
  /// cuts it until the rest loads.
  GalleryGroup? groupOf(int index) {
    final local = index - _first;
    if (local < 0 || local >= entries.length) return null;
    final messageId = entries[local].messageId;
    var first = local;
    while (first > 0 && entries[first - 1].messageId == messageId) {
      first--;
    }
    var last = local;
    while (last < entries.length - 1 &&
        entries[last + 1].messageId == messageId) {
      last++;
    }
    return GalleryGroup(start: _first + first, length: last - first + 1);
  }

  /// Copies the entity with the given fields; a count given as `(null,)`
  /// becomes not known.
  ChatMediaGalleryStateEntity copyWith({
    List<ChatMediaEntry>? entries,
    (int?,)? skippedBefore,
    (int?,)? skippedAfter,
    bool? paging,
    bool? finding,
    bool? shownRemoved,
  }) => ChatMediaGalleryStateEntity(
    chatId: chatId,
    anchor: anchor,
    entries: entries ?? this.entries,
    skippedBefore: switch (skippedBefore) {
      (final count,) => count,
      null => this.skippedBefore,
    },
    skippedAfter: switch (skippedAfter) {
      (final count,) => count,
      null => this.skippedAfter,
    },
    paging: paging ?? this.paging,
    finding: finding ?? this.finding,
    shownRemoved: shownRemoved ?? this.shownRemoved,
  );

  @override
  List<Object?> get props => [
    chatId,
    anchor,
    entries,
    skippedBefore,
    skippedAfter,
    paging,
    finding,
    shownRemoved,
  ];
}

/// {@template chat_media_gallery_state}
/// ChatMediaGalleryState.
/// {@endtemplate}
sealed class ChatMediaGalleryState extends _$ChatMediaGalleryStateBase {
  /// {@macro chat_media_gallery_state}
  const ChatMediaGalleryState({
    required super.data,
    required super.message,
    super.error,
  });

  /// Idle
  /// {@macro chat_media_gallery_state}
  const factory ChatMediaGalleryState.idle({
    required ChatMediaGalleryStateEntity data,
    String message,
    Object? error,
  }) = ChatMediaGalleryState$Idle;

  /// Processing
  /// {@macro chat_media_gallery_state}
  const factory ChatMediaGalleryState.processing({
    required ChatMediaGalleryStateEntity data,
    String message,
    Object? error,
  }) = ChatMediaGalleryState$Processing;

  /// Failed
  /// {@macro chat_media_gallery_state}
  const factory ChatMediaGalleryState.failed({
    required ChatMediaGalleryStateEntity data,
    String message,
    Object? error,
  }) = ChatMediaGalleryState$Failed;

  /// Initial
  /// {@macro chat_media_gallery_state}
  factory ChatMediaGalleryState.initial({
    required ChatMediaGalleryStateEntity data,
    String? message,
    Object? error,
  }) => ChatMediaGalleryState$Idle(
    data: data,
    message: message ?? 'Initial',
    error: error,
  );
}

/// Idle
final class ChatMediaGalleryState$Idle extends ChatMediaGalleryState {
  /// {@macro chat_media_gallery_state}
  const ChatMediaGalleryState$Idle({
    required super.data,
    super.message = 'Idle',
    super.error,
  });

  @override
  String get type => 'idle';
}

/// Processing
final class ChatMediaGalleryState$Processing extends ChatMediaGalleryState {
  /// {@macro chat_media_gallery_state}
  const ChatMediaGalleryState$Processing({
    required super.data,
    super.message = 'Processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// Failed
final class ChatMediaGalleryState$Failed extends ChatMediaGalleryState {
  /// {@macro chat_media_gallery_state}
  const ChatMediaGalleryState$Failed({
    required super.data,
    super.message = 'Failed',
    super.error,
  });

  @override
  String get type => 'failed';
}

/// Pattern matching for [ChatMediaGalleryState].
typedef ChatMediaGalleryStateMatch<R, S extends ChatMediaGalleryState> =
    R Function(S element);

@immutable
abstract base class _$ChatMediaGalleryStateBase {
  const _$ChatMediaGalleryStateBase({
    required this.data,
    required this.message,
    this.error,
  });

  /// Type alias for [ChatMediaGalleryState].
  abstract final String type;

  /// Data entity payload.
  @nonVirtual
  final ChatMediaGalleryStateEntity data;

  /// Message or description.
  @nonVirtual
  final String message;

  /// Error object.
  @nonVirtual
  final Object? error;

  /// Check if is Idle.
  bool get isIdle => this is ChatMediaGalleryState$Idle;

  /// Check if is Processing.
  bool get isProcessing => this is ChatMediaGalleryState$Processing;

  /// Check if is Failed.
  bool get isFailed => this is ChatMediaGalleryState$Failed;

  /// Pattern matching for [ChatMediaGalleryState].
  R map<R>({
    required ChatMediaGalleryStateMatch<R, ChatMediaGalleryState$Idle> idle,
    required ChatMediaGalleryStateMatch<R, ChatMediaGalleryState$Processing>
    processing,
    required ChatMediaGalleryStateMatch<R, ChatMediaGalleryState$Failed> failed,
  }) => switch (this) {
    ChatMediaGalleryState$Idle s => idle(s),
    ChatMediaGalleryState$Processing s => processing(s),
    ChatMediaGalleryState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Pattern matching for [ChatMediaGalleryState].
  R maybeMap<R>({
    required R Function() orElse,
    ChatMediaGalleryStateMatch<R, ChatMediaGalleryState$Idle>? idle,
    ChatMediaGalleryStateMatch<R, ChatMediaGalleryState$Processing>? processing,
    ChatMediaGalleryStateMatch<R, ChatMediaGalleryState$Failed>? failed,
  }) => map<R>(
    idle: idle ?? (_) => orElse(),
    processing: processing ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Pattern matching for [ChatMediaGalleryState].
  R? mapOrNull<R>({
    ChatMediaGalleryStateMatch<R, ChatMediaGalleryState$Idle>? idle,
    ChatMediaGalleryStateMatch<R, ChatMediaGalleryState$Processing>? processing,
    ChatMediaGalleryStateMatch<R, ChatMediaGalleryState$Failed>? failed,
  }) => map<R?>(
    idle: idle ?? (_) => null,
    processing: processing ?? (_) => null,
    failed: failed ?? (_) => null,
  );

  @override
  int get hashCode => Object.hash(type, data);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is _$ChatMediaGalleryStateBase &&
          type == other.type &&
          identical(data, other.data));

  @override
  String toString() => 'ChatMediaGalleryState.$type{message: $message}';
}
