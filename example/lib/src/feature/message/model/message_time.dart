/// When a message was sent, as its row and the media viewer say it.
abstract final class MessageTime {
  /// `HH:mm` of [sentAt] in local time.
  static String clock(DateTime sentAt) {
    final local = sentAt.toLocal();
    final hours = local.hour.toString().padLeft(2, '0');
    final minutes = local.minute.toString().padLeft(2, '0');
    return '$hours:$minutes';
  }
}
