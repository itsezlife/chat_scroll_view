import 'package:content_model/content_model.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// {@template chat_list_state_entity}
/// What a [ChatListState] carries: the chats of the folder shown, in the
/// list's order, the archived chats the main folder's archive row sums up,
/// and how far the list was read.
/// {@endtemplate}
class ChatListStateEntity extends Equatable {
  /// {@macro chat_list_state_entity}
  const ChatListStateEntity({
    this.folder = ChatFolder.main,
    this.chats = const [],
    this.archived = const [],
    this.loaded = false,
    this.hasMore = true,
  });

  /// The folder shown.
  final ChatFolder folder;

  /// The folder's chats, in order.
  final List<ChatSummary> chats;

  /// The archive's chats, in order: what the archive row sums up while the
  /// main folder shows.
  final List<ChatSummary> archived;

  /// Whether the list kept on the device was read: before it, an empty
  /// [chats] means not known yet, not none.
  final bool loaded;

  /// Whether the server may have chats past the pages read.
  final bool hasMore;

  /// Whether the archive row shows: the main folder, with archived chats.
  bool get showsArchive => folder == ChatFolder.main && archived.isNotEmpty;

  /// Copies the entity with the given fields.
  ChatListStateEntity copyWith({
    ChatFolder? folder,
    List<ChatSummary>? chats,
    List<ChatSummary>? archived,
    bool? loaded,
    bool? hasMore,
  }) => ChatListStateEntity(
    folder: folder ?? this.folder,
    chats: chats ?? this.chats,
    archived: archived ?? this.archived,
    loaded: loaded ?? this.loaded,
    hasMore: hasMore ?? this.hasMore,
  );

  @override
  List<Object?> get props => [folder, chats, archived, loaded, hasMore];
}

/// {@template chat_list_state}
/// ChatListState.
/// {@endtemplate}
sealed class ChatListState extends _$ChatListStateBase {
  /// {@macro chat_list_state}
  const ChatListState({
    required super.data,
    required super.message,
    super.error,
  });

  /// Idle
  /// {@macro chat_list_state}
  const factory ChatListState.idle({
    required ChatListStateEntity data,
    String message,
    Object? error,
  }) = ChatListState$Idle;

  /// Processing
  /// {@macro chat_list_state}
  const factory ChatListState.processing({
    required ChatListStateEntity data,
    String message,
    Object? error,
  }) = ChatListState$Processing;

  /// Failed
  /// {@macro chat_list_state}
  const factory ChatListState.failed({
    required ChatListStateEntity data,
    String message,
    Object? error,
  }) = ChatListState$Failed;

  /// Initial
  /// {@macro chat_list_state}
  factory ChatListState.initial({
    required ChatListStateEntity data,
    String? message,
    Object? error,
  }) => ChatListState$Idle(
    data: data,
    message: message ?? 'Initial',
    error: error,
  );
}

/// Idle
final class ChatListState$Idle extends ChatListState {
  /// {@macro chat_list_state}
  const ChatListState$Idle({
    required super.data,
    super.message = 'Idle',
    super.error,
  });

  @override
  String get type => 'idle';
}

/// Processing
final class ChatListState$Processing extends ChatListState {
  /// {@macro chat_list_state}
  const ChatListState$Processing({
    required super.data,
    super.message = 'Processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// Failed
final class ChatListState$Failed extends ChatListState {
  /// {@macro chat_list_state}
  const ChatListState$Failed({
    required super.data,
    super.message = 'Failed',
    super.error,
  });

  @override
  String get type => 'failed';
}

/// Pattern matching for [ChatListState].
typedef ChatListStateMatch<R, S extends ChatListState> = R Function(S element);

@immutable
abstract base class _$ChatListStateBase {
  const _$ChatListStateBase({
    required this.data,
    required this.message,
    this.error,
  });

  /// Type alias for [ChatListState].
  abstract final String type;

  /// Data entity payload.
  @nonVirtual
  final ChatListStateEntity data;

  /// Message or description.
  @nonVirtual
  final String message;

  /// Error object.
  @nonVirtual
  final Object? error;

  /// Check if is Idle.
  bool get isIdle => this is ChatListState$Idle;

  /// Check if is Processing.
  bool get isProcessing => this is ChatListState$Processing;

  /// Check if is Failed.
  bool get isFailed => this is ChatListState$Failed;

  /// Whether another page may be asked: the server may have more and none
  /// is being read. A failed page stays askable (the retry).
  bool get canLoadMore => data.hasMore && !isProcessing;

  /// Pattern matching for [ChatListState].
  R map<R>({
    required ChatListStateMatch<R, ChatListState$Idle> idle,
    required ChatListStateMatch<R, ChatListState$Processing> processing,
    required ChatListStateMatch<R, ChatListState$Failed> failed,
  }) => switch (this) {
    ChatListState$Idle s => idle(s),
    ChatListState$Processing s => processing(s),
    ChatListState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Pattern matching for [ChatListState].
  R maybeMap<R>({
    required R Function() orElse,
    ChatListStateMatch<R, ChatListState$Idle>? idle,
    ChatListStateMatch<R, ChatListState$Processing>? processing,
    ChatListStateMatch<R, ChatListState$Failed>? failed,
  }) => map<R>(
    idle: idle ?? (_) => orElse(),
    processing: processing ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Pattern matching for [ChatListState].
  R? mapOrNull<R>({
    ChatListStateMatch<R, ChatListState$Idle>? idle,
    ChatListStateMatch<R, ChatListState$Processing>? processing,
    ChatListStateMatch<R, ChatListState$Failed>? failed,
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
      (other is _$ChatListStateBase &&
          type == other.type &&
          identical(data, other.data));

  @override
  String toString() => 'ChatListState.$type{message: $message}';
}
