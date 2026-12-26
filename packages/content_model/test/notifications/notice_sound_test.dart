import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const chat = CachedChatId('chat');
  const other = CachedChatId('other');
  const bell = NoticeSound.tone(NoticeToneId('bell'));
  const horn = NoticeSound.tone(NoticeToneId('horn'));
  const standard = NoticeSound.standard();
  const none = NoticeSound.none();

  group('NoticeSounds.of (V-50, N-09): chat, then kind', () {
    for (final (name, own, kind, expected) in const [
      ('neither chose', null, standard, standard),
      ('the kind has a tone', null, bell, bell),
      ('the kind has none', null, none, none),
      ('the chat has a tone', bell, horn, bell),
      ('the chat has none', none, horn, none),
      ('the chat went back to the app\'s own', standard, horn, standard),
      ('the chat has a tone in a silent kind', bell, none, bell),
    ]) {
      test(name, () {
        final sounds = NoticeSounds(group: kind, chats: {chat: ?own});

        expect(sounds.of(chat, ChatKind.group), expected);
        expect(sounds.of(other, ChatKind.group), kind);
        expect(sounds.of(other, ChatKind.direct), standard);
      });
    }
  });

  group('the volume of a choice (V-50, the desktop\'s)', () {
    const loud = NoticeSound.standard(volume: 0.8);

    test('a chat\'s choice with no volume takes its kind\'s', () {
      const sounds = NoticeSounds(
        direct: loud,
        chats: {
          chat: bell,
          other: NoticeSound.tone(NoticeToneId('bell'), volume: 0.1),
        },
      );

      expect(
        sounds.of(chat, ChatKind.direct),
        const NoticeSound.tone(NoticeToneId('bell'), volume: 0.8),
      );
      expect(sounds.of(other, ChatKind.direct).volume, 0.1);
    });

    test('no sound has no volume', () {
      expect(none.withVolume(0.5), none);
      expect(
        const NoticeSounds(
          direct: loud,
          chats: {chat: none},
        ).of(chat, ChatKind.direct),
        none,
      );
    });

    test('at 0 nothing is heard, as with none', () {
      expect(none.isSilent, isTrue);
      expect(bell.withVolume(0).isSilent, isTrue);
      expect(standard.withVolume(0).isSilent, isTrue);
      expect(standard.isSilent, isFalse);
      expect(bell.withVolume(0.1).isSilent, isFalse);
    });

    test('is taken away again', () {
      expect(loud.withVolume(null), standard);
    });
  });

  group('changing the choices', () {
    test('a kind and a chat are set alone', () {
      final sounds = const NoticeSounds()
          .withKind(ChatKind.group, bell)
          .withKind(ChatKind.channel, none)
          .withChat(chat, horn);

      expect(
        sounds,
        const NoticeSounds(group: bell, channel: none, chats: {chat: horn}),
      );
      expect(sounds.direct, standard);
    });

    test('null takes a chat\'s own choice away', () {
      final sounds = const NoticeSounds()
          .withChat(chat, horn)
          .withChat(other, bell)
          .withChat(chat, null);

      expect(sounds, const NoticeSounds(chats: {other: bell}));
      expect(sounds.of(chat, ChatKind.direct), standard);
    });

    test('equal by value, the chats in any order', () {
      const one = NoticeSounds(chats: {chat: horn, other: bell});
      const two = NoticeSounds(chats: {other: bell, chat: horn});

      expect(one, two);
      expect(one.hashCode, two.hashCode);
      expect(one, isNot(const NoticeSounds(chats: {chat: horn, other: none})));
      expect(one, isNot(const NoticeSounds(chats: {chat: horn})));
    });

    test('they are part of the device\'s settings', () {
      const before = NotificationSettings(inChatSound: false);
      final after = before.withDevice(sounds: const NoticeSounds(group: bell));

      expect(after, isNot(before));
      expect(after.inChatSound, isFalse);
      expect(
        after.withAccount(AccountNotifySettings.standard).sounds.group,
        bell,
      );
      expect(after.withDevice(inChatSound: true).sounds.group, bell);
    });
  });
}
