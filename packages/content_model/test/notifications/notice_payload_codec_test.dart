import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

final Uint8List _key = Uint8List.fromList(List.generate(32, (i) => i));
final Uint8List _nonce = Uint8List.fromList(List.generate(12, (i) => 0xa0 + i));

const _chat = CachedChatId('42');

MessageNotice _notice({MessagePreview? preview}) => MessageNotice(
  chat: _chat,
  messageId: 7,
  sender: const NoticeSender(name: 'Anna', id: UserId(3), avatarVersion: 2),
  chatTitle: 'Team',
  chatKind: ChatKind.group,
  date: DateTime.utc(2026, 12, 11, 10, 30),
  preview: preview,
  mention: true,
  origin: NoticeOrigin.push,
);

final Map<String, PushWakeUp> _cases = {
  'msg_text': PushWakeUp.message(
    _notice(preview: MessagePreview.text('hello')),
    pts: 100,
  ),
  'msg_photos': PushWakeUp.message(
    _notice(
      preview: const MessagePreview(
        kind: MessagePreviewKind.photo,
        count: 3,
        text: RichText.plain('caption'),
      ),
    ),
    pts: 101,
  ),
  'msg_hidden': PushWakeUp.message(_notice(), pts: 102),
  'read': const PushWakeUp.read(_chat, maxId: 7, pts: 103),
  'del': const PushWakeUp.deleted(_chat, ids: [5, 6], pts: 104),
  'sync': const PushWakeUp.sync(pts: 105),
};

/// The fixtures a server's sealing is checked against: key, nonce, and the
/// sealed string of each case.
final File _fixtures = File('test/notifications/fixtures/notice_payload_v1.json');

void main() {
  final codec = NoticePayloadCodec(_key, nonce: () => _nonce);

  group('round trip', () {
    for (final MapEntry(key: name, value: wakeUp) in _cases.entries) {
      test(name, () {
        expect(codec.decode(codec.encode(wakeUp)), wakeUp);
      });
    }

    test('with a random nonce each sealing differs and opens', () {
      final random = NoticePayloadCodec(_key);
      final wakeUp = _cases['msg_text']!;
      final first = random.encode(wakeUp);
      final second = random.encode(wakeUp);

      expect(first, isNot(second));
      expect(random.decode(first), wakeUp);
      expect(random.decode(second), wakeUp);
    });
  });

  group('the envelope', () {
    test('names version 1 and the key id, the first 8 bytes of SHA-256', () {
      final envelope =
          jsonDecode(codec.encode(_cases['sync']!)) as Map<String, Object?>;

      expect(envelope['v'], 1);
      expect(
        envelope['kid'],
        base64.encode(NoticePayloadCodec.keyIdOf(_key)),
      );
      expect(NoticePayloadCodec.keyIdOf(_key), hasLength(8));
      expect(codec.keyId, NoticePayloadCodec.keyIdOf(_key));
    });

    test('a new key is 32 random bytes', () {
      final key = NoticePayloadCodec.newKey();
      expect(key, hasLength(32));
      expect(key, isNot(NoticePayloadCodec.newKey()));
    });

    test('a key of another length is refused', () {
      expect(() => NoticePayloadCodec(Uint8List(16)), throwsArgumentError);
    });

    test('matches the shared fixtures', () {
      final fixtures =
          jsonDecode(_fixtures.readAsStringSync()) as Map<String, Object?>;
      expect(fixtures['key'], base64.encode(_key));
      expect(fixtures['nonce'], base64.encode(_nonce));
      final sealed = fixtures['cases']! as Map<String, Object?>;
      expect(sealed.keys.toSet(), _cases.keys.toSet());
      for (final MapEntry(key: name, value: wakeUp) in _cases.entries) {
        expect(sealed[name], codec.encode(wakeUp), reason: name);
        expect(codec.decode(sealed[name]! as String), wakeUp, reason: name);
      }
    });
  });

  group('refused', () {
    final sealed = codec.encode(_cases['msg_text']!);
    final envelope = jsonDecode(sealed) as Map<String, Object?>;

    String with_(String key, Object? value) =>
        jsonEncode({...envelope, key: value});

    test('a tampered body', () {
      final bytes = base64.decode(envelope['p']! as String);
      bytes[bytes.length - 1] ^= 1;
      expect(
        () => codec.decode(with_('p', base64.encode(bytes))),
        throwsFormatException,
      );
    });

    test('a body sealed under another key', () {
      final other = NoticePayloadCodec(
        Uint8List.fromList(List.generate(32, (i) => 255 - i)),
      );
      expect(
        () => codec.decode(other.encode(_cases['sync']!)),
        throwsFormatException,
      );
    });

    test('a body moved under another key id', () {
      expect(
        () => codec.decode(with_('kid', base64.encode(Uint8List(8)))),
        throwsFormatException,
      );
    });

    test('another version, not JSON, missing fields, too short', () {
      expect(() => codec.decode(with_('v', 2)), throwsFormatException);
      expect(() => codec.decode('not json'), throwsFormatException);
      expect(() => codec.decode('[]'), throwsFormatException);
      expect(() => codec.decode(with_('p', null)), throwsFormatException);
      expect(() => codec.decode(with_('p', 'AAAA')), throwsFormatException);
      expect(() => codec.decode(with_('p', '%%%')), throwsFormatException);
    });
  });
}
