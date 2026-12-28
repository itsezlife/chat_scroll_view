import 'package:chat_ui/src/sound_picker/sound_picker_scope.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chat = CachedChatId('chat');
  const bell = NoticeSound.tone(NoticeToneId('bell'));
  const none = NoticeSound.none();
  const standard = NoticeSound.standard();
  const group = SoundPickerScope.kind(ChatKind.group);
  const own = SoundPickerScope.chat(chat, ChatKind.group);

  test('a chat follows its kind until it has a sound of its own', () {
    final sounds = group.choose(const NoticeSounds(), bell);

    expect(own.ownIn(sounds), isNull);
    expect(own.soundIn(sounds), bell);
    expect(group.ownIn(sounds), bell);
    expect(group.soundIn(sounds), bell);

    final silenced = own.choose(sounds, none);
    expect(own.ownIn(silenced), none);
    expect(own.soundIn(silenced), none);
    expect(group.soundIn(silenced), bell);
  });

  test('taking the choice back', () {
    final sounds = own.choose(group.choose(const NoticeSounds(), bell), none);

    expect(own.soundIn(own.choose(sounds, null)), bell);
    expect(group.soundIn(group.choose(sounds, null)), standard);
  });

  test('scopes compare by what they are of', () {
    expect(own, const SoundPickerScope.chat(chat, ChatKind.group));
    expect(own, isNot(const SoundPickerScope.chat(chat, ChatKind.direct)));
    expect(group, isNot(own));
    expect(group, isNot(const SoundPickerScope.kind(ChatKind.channel)));
  });
}
