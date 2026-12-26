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

  test('a copy of an opened message is opened', () {
    final opened = message.withContentOpened();

    expect(opened.copyWith(content: 'Bye').contentOpened, isTrue);
    expect(opened.withReactions(null).contentOpened, isTrue);
  });
}
