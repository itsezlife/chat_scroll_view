import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const bell = NoticeSound.tone(NoticeToneId('bell'));
  const none = NoticeSound.none();
  final notice = MessageNotice(
    chat: const CachedChatId('chat'),
    messageId: 1,
    sender: const NoticeSender(name: 'Anna'),
    chatTitle: 'Chat',
    date: DateTime.utc(2026),
  );

  group('an alert without its sound keeps the rest', () {
    for (final (alert, left) in [
      (
        const NoticeAlert.system(sound: bell),
        const NoticeAlert.system(sound: none),
      ),
      (
        const NoticeAlert.inApp(sound: bell, vibrate: true, preview: true),
        const NoticeAlert.inApp(sound: none, vibrate: true, preview: true),
      ),
      (
        NoticeAlert.banner(notice, sound: bell, vibrate: true),
        NoticeAlert.banner(notice, sound: none, vibrate: true),
      ),
      // The open chat's is all sound.
      (const NoticeAlert.inChat(), const NoticeAlert.none()),
    ]) {
      test('$alert', () {
        expect(alert.isAudible, isTrue);
        expect(alert.withoutSound(), left);
        expect(left.isAudible, isFalse);
      });
    }

    test('one shown quietly stays so', () {
      expect(const NoticeAlert.none().withoutSound(), const NoticeAlert.none());
      expect(const NoticeAlert.none().isAudible, isFalse);
    });
  });
}
