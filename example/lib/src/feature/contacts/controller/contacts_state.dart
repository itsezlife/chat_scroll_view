import 'package:content_model/content_model.dart'
    show CachedChatId, ChatSummary;
import 'package:flutter/foundation.dart' show immutable, nonVirtual;

/// What the contacts page shows, carried by every [ContactsState].
@immutable
final class ContactsStateEntity {
  /// The [people] of the direct chats, those of [changing] with a change on
  /// its way.
  const ContactsStateEntity({required this.people, this.changing = const {}});

  /// The direct chats with other people, contacts or not.
  final List<ChatSummary> people;

  /// The chats whose person's change is on its way: they take no other.
  final Set<CachedChatId> changing;

  /// The people who are contacts.
  List<ChatSummary> get contacts => [
    for (final chat in people)
      if (chat.contact) chat,
  ];

  /// The people "Add contact" offers: not contacts, no change on its way.
  List<ChatSummary> get others => [
    for (final chat in people)
      if (!chat.contact && !changing.contains(chat.chat)) chat,
  ];

  /// This with the given fields replaced.
  ContactsStateEntity copyWith({
    List<ChatSummary>? people,
    Set<CachedChatId>? changing,
  }) => ContactsStateEntity(
    people: people ?? this.people,
    changing: changing ?? this.changing,
  );
}

/// Where the contacts page stands.
sealed class ContactsState extends _$ContactsStateBase {
  const ContactsState({
    required super.data,
    required super.message,
    super.error,
  });

  /// No change on its way.
  const factory ContactsState.idle({
    required ContactsStateEntity data,
    String message,
    Object? error,
  }) = ContactsState$Idle;

  /// At least one change on its way.
  const factory ContactsState.processing({
    required ContactsStateEntity data,
    String message,
    Object? error,
  }) = ContactsState$Processing;

  /// The last change was not taken; `error` says why.
  const factory ContactsState.failed({
    required ContactsStateEntity data,
    String message,
    Object? error,
  }) = ContactsState$Failed;

  /// Before anything happened.
  factory ContactsState.initial({required ContactsStateEntity data}) =>
      ContactsState$Idle(data: data, message: 'initial');
}

/// See [ContactsState.idle].
final class ContactsState$Idle extends ContactsState {
  /// See [ContactsState.idle].
  const ContactsState$Idle({
    required super.data,
    super.message = 'idle',
    super.error,
  });

  @override
  String get type => 'idle';
}

/// See [ContactsState.processing].
final class ContactsState$Processing extends ContactsState {
  /// See [ContactsState.processing].
  const ContactsState$Processing({
    required super.data,
    super.message = 'processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// See [ContactsState.failed].
final class ContactsState$Failed extends ContactsState {
  /// See [ContactsState.failed].
  const ContactsState$Failed({
    required super.data,
    super.message = 'failed',
    super.error,
  });

  @override
  String get type => 'failed';
}

/// Pattern matching for [ContactsState].
typedef ContactsStateMatch<R, S extends ContactsState> = R Function(S element);

@immutable
abstract base class _$ContactsStateBase {
  const _$ContactsStateBase({
    required this.data,
    required this.message,
    this.error,
  });

  /// The variant's name.
  abstract final String type;

  /// What the screen shows, whatever the phase.
  @nonVirtual
  final ContactsStateEntity data;

  /// What happened, for the log: never shown, never the user's content.
  @nonVirtual
  final String message;

  /// Why the last operation failed.
  @nonVirtual
  final Object? error;

  /// Whether this is [ContactsState.idle].
  bool get isIdle => this is ContactsState$Idle;

  /// Whether this is [ContactsState.processing].
  bool get isProcessing => this is ContactsState$Processing;

  /// Whether this is [ContactsState.failed].
  bool get isFailed => this is ContactsState$Failed;

  /// Answers by variant.
  R map<R>({
    required ContactsStateMatch<R, ContactsState$Idle> idle,
    required ContactsStateMatch<R, ContactsState$Processing> processing,
    required ContactsStateMatch<R, ContactsState$Failed> failed,
  }) => switch (this) {
    final ContactsState$Idle s => idle(s),
    final ContactsState$Processing s => processing(s),
    final ContactsState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  /// Answers by variant, [orElse] for one not given.
  R maybeMap<R>({
    required R Function() orElse,
    ContactsStateMatch<R, ContactsState$Idle>? idle,
    ContactsStateMatch<R, ContactsState$Processing>? processing,
    ContactsStateMatch<R, ContactsState$Failed>? failed,
  }) => map<R>(
    idle: idle ?? (_) => orElse(),
    processing: processing ?? (_) => orElse(),
    failed: failed ?? (_) => orElse(),
  );

  /// Answers by variant, null for one not given.
  R? mapOrNull<R>({
    ContactsStateMatch<R, ContactsState$Idle>? idle,
    ContactsStateMatch<R, ContactsState$Processing>? processing,
    ContactsStateMatch<R, ContactsState$Failed>? failed,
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
      other is _$ContactsStateBase &&
          type == other.type &&
          identical(data, other.data);

  @override
  String toString() => 'ContactsState.$type{message: $message}';
}
