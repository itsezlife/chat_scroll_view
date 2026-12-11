import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/notifications/message_notice.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// What a push carries once opened: the account's cursor [pts] after the
/// change, and the change itself when a device that is not running must
/// show it.
@immutable
sealed class PushWakeUp {
  /// A new message: its [notice].
  const factory PushWakeUp.message(MessageNotice notice, {required int pts}) =
      PushWakeUp$Message;

  /// [chat] was read up to [maxId] on some device.
  const factory PushWakeUp.read(
    CachedChatId chat, {
    required int maxId,
    required int pts,
  }) = PushWakeUp$Read;

  /// The messages [ids] of [chat] were deleted.
  const factory PushWakeUp.deleted(
    CachedChatId chat, {
    required List<int> ids,
    required int pts,
  }) = PushWakeUp$Deleted;

  const PushWakeUp._();

  /// The account's cursor after the change.
  int get pts;
}

/// [PushWakeUp.message].
final class PushWakeUp$Message extends PushWakeUp {
  /// See [PushWakeUp.message].
  const PushWakeUp$Message(this.notice, {required this.pts}) : super._();

  /// The message, as a notice from a push.
  final MessageNotice notice;

  @override
  final int pts;

  @override
  bool operator ==(Object other) =>
      other is PushWakeUp$Message && other.notice == notice && other.pts == pts;

  @override
  int get hashCode => Object.hash(notice, pts);

  @override
  String toString() => 'PushWakeUp.message($notice, $pts)';
}

/// [PushWakeUp.read].
final class PushWakeUp$Read extends PushWakeUp {
  /// See [PushWakeUp.read].
  const PushWakeUp$Read(this.chat, {required this.maxId, required this.pts})
    : super._();

  /// The chat.
  final CachedChatId chat;

  /// The newest message read.
  final int maxId;

  @override
  final int pts;

  @override
  bool operator ==(Object other) =>
      other is PushWakeUp$Read &&
      other.chat == chat &&
      other.maxId == maxId &&
      other.pts == pts;

  @override
  int get hashCode => Object.hash(chat, maxId, pts);

  @override
  String toString() => 'PushWakeUp.read($chat, $maxId, $pts)';
}

/// [PushWakeUp.deleted].
final class PushWakeUp$Deleted extends PushWakeUp {
  /// See [PushWakeUp.deleted].
  const PushWakeUp$Deleted(this.chat, {required this.ids, required this.pts})
    : super._();

  /// The chat.
  final CachedChatId chat;

  /// The messages deleted.
  final List<int> ids;

  @override
  final int pts;

  @override
  bool operator ==(Object other) =>
      other is PushWakeUp$Deleted &&
      other.chat == chat &&
      ValueEquality.lists(other.ids, ids) &&
      other.pts == pts;

  @override
  int get hashCode => Object.hash(chat, Object.hashAll(ids), pts);

  @override
  String toString() => 'PushWakeUp.deleted($chat, ${ids.length} ids, $pts)';
}
