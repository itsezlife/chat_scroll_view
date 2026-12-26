import 'package:chat_composer/chat_composer.dart' show ComposerInputQuery;
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:content_model/content_model.dart' show PageToken;
import 'package:flutter/foundation.dart' show immutable, nonVirtual;

const Object _null = Object();

/// What a chat's suggestion panel holds, whatever the server's answer is
/// doing.
@immutable
final class MentionSuggestionsEntity {
  /// What there is for [query].
  const MentionSuggestionsEntity({
    this.query,
    this.items = const [],
    this.next,
    this.isSlow = false,
  });

  /// The token at the caret; null for none, and there is no panel then.
  final ComposerInputQuery? query;

  /// What the token may become: the server's answer, or while it is asked
  /// again, what fits of the answer before.
  final List<MentionSuggestion> items;

  /// Where the next page starts; null when [items] are all there is.
  final PageToken? next;

  /// Whether the server has taken long enough to say so.
  final bool isSlow;

  /// Copies it with the fields given; [next] is cleared by a null.
  MentionSuggestionsEntity copyWith({
    ComposerInputQuery? query,
    List<MentionSuggestion>? items,
    Object? next = _null,
    bool? isSlow,
  }) => MentionSuggestionsEntity(
    query: query ?? this.query,
    items: items ?? this.items,
    next: identical(next, _null) ? this.next : next as PageToken?,
    isSlow: isSlow ?? this.isSlow,
  );
}

/// Where the question what a typed token may become stands with the server.
sealed class MentionSuggestionsState extends _$MentionSuggestionsStateBase {
  const MentionSuggestionsState({
    required super.data,
    required super.message,
    super.error,
  });

  /// No token, or its answer is here.
  const factory MentionSuggestionsState.idle({
    required MentionSuggestionsEntity data,
    String message,
    Object? error,
  }) = MentionSuggestionsState$Idle;

  /// The server is asked, or about to be.
  const factory MentionSuggestionsState.processing({
    required MentionSuggestionsEntity data,
    String message,
    Object? error,
  }) = MentionSuggestionsState$Processing;

  /// The server was not reached or refused, as `error` says.
  const factory MentionSuggestionsState.failed({
    required MentionSuggestionsEntity data,
    String message,
    Object? error,
  }) = MentionSuggestionsState$Failed;
}

/// See [MentionSuggestionsState.idle].
final class MentionSuggestionsState$Idle extends MentionSuggestionsState {
  /// See [MentionSuggestionsState.idle].
  const MentionSuggestionsState$Idle({
    required super.data,
    super.message = 'idle',
    super.error,
  });

  @override
  String get type => 'idle';
}

/// See [MentionSuggestionsState.processing].
final class MentionSuggestionsState$Processing extends MentionSuggestionsState {
  /// See [MentionSuggestionsState.processing].
  const MentionSuggestionsState$Processing({
    required super.data,
    super.message = 'processing',
    super.error,
  });

  @override
  String get type => 'processing';
}

/// See [MentionSuggestionsState.failed].
final class MentionSuggestionsState$Failed extends MentionSuggestionsState {
  /// See [MentionSuggestionsState.failed].
  const MentionSuggestionsState$Failed({
    required super.data,
    super.message = 'failed',
    super.error,
  });

  @override
  String get type => 'failed';
}

/// Pattern matching for [MentionSuggestionsState].
typedef MentionSuggestionsStateMatch<R, S extends MentionSuggestionsState> =
    R Function(S element);

@immutable
abstract base class _$MentionSuggestionsStateBase {
  const _$MentionSuggestionsStateBase({
    required this.data,
    required this.message,
    this.error,
  });

  /// The variant's name.
  abstract final String type;

  /// What the panel holds.
  @nonVirtual
  final MentionSuggestionsEntity data;

  /// What happened, for the log: never shown, never what the user typed.
  @nonVirtual
  final String message;

  /// Why the last request failed.
  @nonVirtual
  final Object? error;

  /// Whether this is [MentionSuggestionsState.idle].
  bool get isIdle => this is MentionSuggestionsState$Idle;

  /// Whether this is [MentionSuggestionsState.processing].
  bool get isProcessing => this is MentionSuggestionsState$Processing;

  /// Whether this is [MentionSuggestionsState.failed].
  bool get isFailed => this is MentionSuggestionsState$Failed;

  /// Answers by variant.
  R map<R>({
    required MentionSuggestionsStateMatch<R, MentionSuggestionsState$Idle> idle,
    required MentionSuggestionsStateMatch<R, MentionSuggestionsState$Processing>
    processing,
    required MentionSuggestionsStateMatch<R, MentionSuggestionsState$Failed>
    failed,
  }) => switch (this) {
    final MentionSuggestionsState$Idle s => idle(s),
    final MentionSuggestionsState$Processing s => processing(s),
    final MentionSuggestionsState$Failed s => failed(s),
    _ => throw AssertionError(),
  };

  @override
  int get hashCode => Object.hash(type, data);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _$MentionSuggestionsStateBase &&
          type == other.type &&
          identical(data, other.data);

  @override
  String toString() => 'MentionSuggestionsState.$type{message: $message}';
}
