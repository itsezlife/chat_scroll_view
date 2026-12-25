/// The backend's ids and the app's, both ways.
///
/// **Seam:** `BackendIds`.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/backend_ids.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a chat is named by its cache key and found again by it', () {
    expect(BackendIds.chatOf(42), const CachedChatId('backend.42'));
    expect(BackendIds.chatIdOf(const CachedChatId('backend.42')), 42);
  });

  test("another source's chat has no backend id, and is refused where one "
      'is needed', () {
    for (final chat in const ['ada', '42', 'backend.', 'backend.ada']) {
      expect(BackendIds.chatIdOf(CachedChatId(chat)), isNull, reason: chat);
      expect(
        () => BackendIds.requireChatIdOf(CachedChatId(chat)),
        throwsArgumentError,
        reason: chat,
      );
    }
  });

  test('a sender names its user; a name of the shipped history none', () {
    expect(BackendIds.senderOf(7), 'user7');
    expect(BackendIds.userOfSender('user7'), const UserId(7));
    expect(BackendIds.userOfSender('alice'), isNull);
    expect(BackendIds.userOfSender('username'), isNull);
  });

  test('a user is the same number on both sides', () {
    expect(BackendIds.userIdOf(BackendIds.userOf(7)), 7);
  });
}
