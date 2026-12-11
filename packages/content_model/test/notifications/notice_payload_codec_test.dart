import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// The fixture the server's sealing is tested against too: the same key,
/// nonces, notices and the data they seal to.
final File _fixture = File(
  '../../example/supabase/functions/push_dispatch/fixtures/notice_v1.json',
);

final Uint8List _key = Uint8List.fromList(List.generate(32, (i) => i));
final Uint8List _keyId = NoticePayloadCodec.keyIdOf(_key);

const _chat = CachedChatId('7');

MessageNotice _notice({MessagePreview? preview}) => MessageNotice(
  chat: _chat,
  messageId: 105,
  sender: const NoticeSender(
    name: 'Anna',
    id: UserId(3),
    avatarUrl: 'https://example.invalid/a.png',
  ),
  chatTitle: 'Team',
  chatKind: ChatKind.group,
  chatAvatarUrl: 'https://example.invalid/t.png',
  date: DateTime.utc(2026, 12, 11, 10, 30),
  preview: preview,
  mention: true,
  origin: NoticeOrigin.push,
);

final Map<String, PushWakeUp> _cases = {
  'text': PushWakeUp.message(
    _notice(preview: MessagePreview.text('hello')),
    pts: 100,
  ),
  'photo': PushWakeUp.message(
    _notice(
      preview: const MessagePreview(
        kind: MessagePreviewKind.photo,
        text: RichText.plain('caption'),
      ),
    ),
    pts: 101,
  ),
  'hidden': PushWakeUp.message(_notice(), pts: 102),
  'read': const PushWakeUp.read(_chat, maxId: 7, pts: 103),
  'del': const PushWakeUp.deleted(_chat, ids: [5, 6], pts: 104),
};

Uint8List _b64(Object? value) => base64.decode(value! as String);

void main() {
  final codec = NoticePayloadCodec(key: _key, keyId: _keyId);

  group('round trip', () {
    for (final MapEntry(key: name, value: wakeUp) in _cases.entries) {
      test(name, () => expect(codec.decode(codec.encode(wakeUp)), wakeUp));
    }

    test('each sealing takes a fresh nonce and opens', () {
      final wakeUp = _cases['text']!;
      final first = codec.encode(wakeUp);
      final second = codec.encode(wakeUp);

      expect(first['p'], isNot(second['p']));
      expect(codec.decode(second), wakeUp);
    });

    test('the data is three strings: version 1, the key id, the notice', () {
      final data = codec.encode(_cases['read']!);

      expect(data.keys, ['v', 'kid', 'p']);
      expect(data['v'], '1');
      expect(_b64(data['kid']), _keyId);
    });
  });

  group('the shared fixture', () {
    final fixture =
        jsonDecode(_fixture.readAsStringSync()) as Map<String, Object?>;
    final key = _b64(fixture['key']);
    final keyId = _b64(fixture['key_id']);
    final cases = (fixture['cases']! as List<Object?>)
        .cast<Map<String, Object?>>();

    for (final (index, entry) in cases.indexed) {
      final wire = entry['wire']! as Map<String, Object?>;
      final notice = entry['notice']! as Map<String, Object?>;

      test('case $index (${notice['k']}) opens to its notice', () {
        final decoded = NoticePayloadCodec(key: key, keyId: keyId).decode(wire);

        expect(decoded.pts, notice['pts']);
        switch (decoded) {
          case PushWakeUp$Message(notice: final message):
            expect(message.chat, CachedChatId('${notice['chat']}'));
            expect(message.messageId, notice['msg']);
            expect(message.chatTitle, notice['chat_title']);
            expect(message.sender.name, notice['sender']);
            expect(message.sender.id, notice['sender_id']);
            expect(message.sender.avatarUrl, notice['avatar']);
            expect(message.preview?.text.plain, notice['text']);
            expect(message.mention, notice['mention']);
            expect(message.silent, notice['silent']);
            expect(message.date.millisecondsSinceEpoch ~/ 1000, notice['date']);
          case PushWakeUp$Read(:final chat, :final maxId):
            expect(chat, CachedChatId('${notice['chat']}'));
            expect(maxId, notice['max_id']);
          case PushWakeUp$Deleted(:final chat, :final ids):
            expect(chat, CachedChatId('${notice['chat']}'));
            expect(ids, notice['ids']);
        }
      });

      test('case $index seals to its wire with its nonce', () {
        final sealing = NoticePayloadCodec(
          key: key,
          keyId: keyId,
          nonce: () => _b64(entry['nonce']),
        );

        expect(sealing.encode(sealing.decode(wire)), wire);
      });
    }
  });

  group('refused', () {
    final data = codec.encode(_cases['text']!);

    Map<String, Object?> replaced(String key, Object? value) => {
      ...data,
      key: value,
    };

    test('a flipped byte', () {
      final bytes = _b64(data['p']);
      bytes[bytes.length - 1] ^= 1;
      expect(
        () => codec.decode(replaced('p', base64.encode(bytes))),
        throwsFormatException,
      );
    });

    test('a notice sealed under another key', () {
      final otherKey = Uint8List.fromList(List.generate(32, (i) => 255 - i));
      final other = NoticePayloadCodec(key: otherKey, keyId: _keyId);
      expect(
        () => codec.decode(other.encode(_cases['read']!)),
        throwsFormatException,
      );
    });

    test('another key id', () {
      expect(
        () => codec.decode(replaced('kid', base64.encode(Uint8List(8)))),
        throwsFormatException,
      );
    });

    test('another version is told apart from a broken notice', () {
      expect(
        () => codec.decode(replaced('v', '2')),
        throwsA(isA<UnknownNoticeVersion>()),
      );
      expect(
        () => codec.decode(replaced('v', null)),
        throwsA(isA<UnknownNoticeVersion>()),
      );
    });

    test('missing or malformed fields, too short', () {
      expect(() => codec.decode(replaced('p', null)), throwsFormatException);
      expect(() => codec.decode(replaced('p', 'AAAA')), throwsFormatException);
      expect(() => codec.decode(replaced('p', '%%%')), throwsFormatException);
    });

    test('a key or key id of another length', () {
      expect(
        () => NoticePayloadCodec(key: Uint8List(16), keyId: _keyId),
        throwsArgumentError,
      );
      expect(
        () => NoticePayloadCodec(key: _key, keyId: Uint8List(4)),
        throwsArgumentError,
      );
    });

    test('a chat id that is not a number cannot be sealed', () {
      expect(
        () => codec.encode(
          const PushWakeUp.read(CachedChatId('x'), maxId: 1, pts: 1),
        ),
        throwsArgumentError,
      );
    });
  });

  test('a new key is 32 random bytes; its id is 8', () {
    final key = NoticePayloadCodec.newKey();
    expect(key, hasLength(32));
    expect(key, isNot(NoticePayloadCodec.newKey()));
    expect(NoticePayloadCodec.keyIdOf(key), hasLength(8));
  });
}
