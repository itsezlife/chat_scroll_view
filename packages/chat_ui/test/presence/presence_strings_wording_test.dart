import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _chat = CachedChatId('c');

ChatActivity _activity(List<(String, SendActionKind)> actions) => ChatActivity([
  for (final (i, (name, kind)) in actions.indexed)
    SendAction(chat: _chat, user: UserId(i), name: name, kind: kind),
]);

void main() {
  final wording = PresenceStringsWording.of(ChromeStringsPresets.english);

  test('activity lines read in the chrome strings', () {
    String? words(ChatKind kind, List<(String, SendActionKind)> actions) =>
        ChatActivityLine.of(_activity(actions), kind: kind).words(wording);

    expect(words(ChatKind.direct, [('Anna', SendActionKind.typing)]), 'typing');
    expect(
      words(ChatKind.direct, [('Anna', SendActionKind.uploadingPhoto)]),
      'sending a photo',
    );
    expect(
      words(ChatKind.group, [('Anna', SendActionKind.typing)]),
      'Anna is typing',
    );
    expect(
      words(ChatKind.group, [
        ('Anna', SendActionKind.typing),
        ('Boris', SendActionKind.choosingSticker),
      ]),
      'Anna, Boris are typing',
    );
    expect(
      words(ChatKind.group, [
        ('Anna', SendActionKind.typing),
        ('Boris', SendActionKind.typing),
        ('Vera', SendActionKind.typing),
      ]),
      'Anna, Boris and 1 more are typing',
    );
  });

  test('a line becomes a label with its animation; nobody is none', () {
    final line = ChatActivityLine.of(
      _activity([('Anna', SendActionKind.choosingSticker)]),
      kind: ChatKind.direct,
    );

    expect(
      wording.labelOf(line),
      const ChatActivityLabel(
        'choosing a sticker',
        indicator: SendActionAnimation.eyes,
      ),
    );
    expect(wording.labelOf(const ChatActivityLine.none()), isNull);
  });

  test('every indicator kind has its animation', () {
    expect(
      [
        for (final kind in SendActionIndicatorKind.values)
          PresenceStringsWording.animationOf(kind).name,
      ],
      [for (final kind in SendActionIndicatorKind.values) kind.name],
    );
  });

  test('status and group lines read in the chrome strings', () {
    final now = DateTime(2026, 3, 5, 14, 30);
    final today = StatusLine.of(
      UserStatus.offline(DateTime(2026, 3, 5, 14, 5).toUtc()),
      now: now,
    );

    expect(today.words(wording, use24h: true), startsWith('last seen at '));
    expect(
      const StatusLine.recently().words(wording, use24h: true),
      'last seen recently',
    );
    expect(
      GroupStatusLine.of(
        const ChatOnline(members: 12, online: 3),
      ).words(wording),
      '12 members, 3 online',
    );
  });
}
