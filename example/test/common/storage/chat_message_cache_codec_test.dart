/// What the device's copy of a message says beside its body: whether its
/// content was opened, which changes without the message changing.
///
/// **Seam:** `ChatMessageCacheCodec`, both ways.
library;

import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = ChatMessageCacheCodec();
  final at = DateTime.utc(2026, 12, 27);
  final message = ChatMessage$User(
    id: 7,
    sender: 'Ann',
    createdAt: at,
    updatedAt: at,
    content: 'Hi',
  );

  test('a message opened stays opened on the device', () {
    final row = codec.encode(message.withContentOpened());

    expect(row.contentOpened, isTrue);
    expect(
      codec.decode(row),
      isA<ChatMessage$User>().having(
        (message) => message.contentOpened,
        'contentOpened',
        isTrue,
      ),
    );
  });

  test('the flag is beside the body: a row marked on the device reads as '
      'opened, one that is not does not', () {
    final row = codec.encode(message);
    bool opened(CachedMessage row) =>
        (codec.decode(row) as ChatMessage$User).contentOpened;

    expect(row.contentOpened, isFalse);
    expect(opened(row), isFalse);
    expect(opened(row.withContentOpened()), isTrue);
    expect(row.withContentOpened().body, row.body);
  });

  test('when it was opened is kept, and the first time counts', () {
    final openedAt = DateTime.utc(2026, 12, 27, 12, 0, 0, 0, 7);
    final opened = message
        .withContentOpened(at: openedAt)
        .withContentOpened(at: at);

    expect(opened.contentOpenedAt, openedAt);
    expect(opened.copyWith(content: 'Bye').contentOpenedAt, openedAt);
    expect(opened.withReactions(null).contentOpenedAt, openedAt);
    final row = codec.encode(opened);
    expect(row.contentOpenedAt, openedAt);
    expect((codec.decode(row) as ChatMessage$User).contentOpenedAt, openedAt);
  });

  group('what goes once opened', () {
    final openedAt = DateTime.utc(2026, 12, 27, 12);
    ChatMessage$User of(MediaLifetime lifetime) => ChatMessage$User(
      id: 7,
      sender: 'Ann',
      createdAt: at,
      updatedAt: at,
      content: '',
      media: [
        MediaItem(
          id: const MediaItemId('7.0'),
          descriptor: const ContentDescriptor(key: ContentKey.document('p')),
          kind: MediaItemKind.photo,
          lifetime: lifetime,
        ),
      ],
    );
    const ten = MediaLifetime.seconds(10);

    // The lifetime, whether and when it was opened, whether it is gone 9 s
    // and 10 s after, and whether it is counted down.
    for (final (name, message, early, late, counts) in [
      (
        'stays',
        of(MediaLifetime.none).withContentOpened(),
        false,
        false,
        false,
      ),
      ('once, not opened', of(MediaLifetime.once), false, false, false),
      (
        'once, opened',
        of(MediaLifetime.once).withContentOpened(at: openedAt),
        true,
        true,
        false,
      ),
      ('10 s, not opened', of(ten), false, false, false),
      (
        '10 s, opened',
        of(ten).withContentOpened(at: openedAt),
        false,
        true,
        true,
      ),
      (
        '10 s, opened nobody knows when',
        of(ten).withContentOpened(),
        true,
        true,
        false,
      ),
    ]) {
      test(name, () {
        expect(
          message.isGoneAt(openedAt.add(const Duration(seconds: 9))),
          early,
        );
        expect(
          message.isGoneAt(openedAt.add(const Duration(seconds: 10))),
          late,
        );
        expect(message.countdown != null, counts);
      });
    }
  });

  test('a copy of an opened message is opened', () {
    final opened = message.withContentOpened();

    expect(opened.copyWith(content: 'Bye').contentOpened, isTrue);
    expect(opened.withReactions(null).contentOpened, isTrue);
  });
}
