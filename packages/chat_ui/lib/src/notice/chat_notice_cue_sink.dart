import 'package:chat_ui/src/cue/chat_cues.dart';
import 'package:content_model/content_model.dart';

/// A [NotificationSink] whose sounds and vibrations inside the app are the
/// cue door's.
///
/// Put it around the sink that draws: [sink] gets a banner with no sound and
/// no vibration in it, and hears nothing of an alert that was all sound. With
/// it no sink plays a sound of the system's for a message seen in the app.
final class ChatNoticeCueSink implements NotificationSink {
  /// Plays by [cues] what [sink] would, and leaves it the rest.
  const ChatNoticeCueSink(this.sink, {required this.cues});

  /// What draws.
  final NotificationSink sink;

  /// What plays.
  final ChatCues cues;

  @override
  Future<void> post(ChatNotices chat, {required NoticeAlert alert}) =>
      sink.post(chat, alert: cues.posted(alert));

  @override
  Future<void> alert(NoticeAlert alert, {required CachedChatId chat}) async {
    final left = cues.alert(alert);
    if (left is NoticeAlert$None) return;
    await sink.alert(left, chat: chat);
  }

  @override
  Future<void> remove(CachedChatId chat) => sink.remove(chat);

  @override
  Future<void> removeAll() => sink.removeAll();

  @override
  Future<void> summarize(NoticeSummary? summary) => sink.summarize(summary);

  @override
  Future<void> setBadge(int count) => sink.setBadge(count);

  @override
  void Function() listen(void Function(NoticeResponse response) onResponse) =>
      sink.listen(onResponse);
}
