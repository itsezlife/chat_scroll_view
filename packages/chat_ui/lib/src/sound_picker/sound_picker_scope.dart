import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// Whose sound a picker chooses.
@immutable
sealed class SoundPickerScope {
  const SoundPickerScope._(this.kind);

  /// Of [chat], which is of [kind].
  const factory SoundPickerScope.chat(CachedChatId chat, ChatKind kind) =
      SoundPickerScope$Chat;

  /// Of every chat of [kind] with none of its own.
  const factory SoundPickerScope.kind(ChatKind kind) = SoundPickerScope$Kind;

  /// The kind of chat.
  final ChatKind kind;

  /// What was chosen for exactly this scope; null for a chat that follows its
  /// kind.
  NoticeSound? ownIn(NoticeSounds sounds);

  /// What sounds here.
  NoticeSound soundIn(NoticeSounds sounds);

  /// [sounds] with [choice] for this scope. Null lets a chat follow its kind
  /// again, and gives a kind the default sound.
  NoticeSounds choose(NoticeSounds sounds, NoticeSound? choice);
}

/// See [SoundPickerScope.chat].
final class SoundPickerScope$Chat extends SoundPickerScope {
  /// Of [chat], which is of [kind].
  const SoundPickerScope$Chat(this.chat, ChatKind kind) : super._(kind);

  /// The chat.
  final CachedChatId chat;

  @override
  NoticeSound? ownIn(NoticeSounds sounds) => sounds.chats[chat];

  @override
  NoticeSound soundIn(NoticeSounds sounds) => sounds.of(chat, kind);

  @override
  NoticeSounds choose(NoticeSounds sounds, NoticeSound? choice) =>
      sounds.withChat(chat, choice);

  @override
  bool operator ==(Object other) =>
      other is SoundPickerScope$Chat &&
      other.chat == chat &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(chat, kind);

  @override
  String toString() => 'SoundPickerScope.chat($chat, ${kind.name})';
}

/// See [SoundPickerScope.kind].
final class SoundPickerScope$Kind extends SoundPickerScope {
  /// Of every chat of [kind] with none of its own.
  const SoundPickerScope$Kind(super.kind) : super._();

  @override
  NoticeSound? ownIn(NoticeSounds sounds) => sounds.forKind(kind);

  @override
  NoticeSound soundIn(NoticeSounds sounds) => sounds.forKind(kind);

  @override
  NoticeSounds choose(NoticeSounds sounds, NoticeSound? choice) =>
      sounds.withKind(kind, choice ?? const NoticeSound.standard());

  @override
  bool operator ==(Object other) =>
      other is SoundPickerScope$Kind && other.kind == kind;

  @override
  int get hashCode => Object.hash(SoundPickerScope$Kind, kind);

  @override
  String toString() => 'SoundPickerScope.kind(${kind.name})';
}
