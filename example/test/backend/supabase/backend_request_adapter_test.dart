/// The domain as the backend's requests name it.
///
/// **Seam:** each member of `BackendRequestAdapter`.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_payloads.dart';

void main() {
  test("a chat by its number; another source's chat is refused", () {
    expect(
      BackendRequestAdapter.chatIdOf(const CachedChatId('backend.42')),
      42,
    );
    for (final chat in const ['ada', '42', 'backend.', 'backend.ada']) {
      expect(
        () => BackendRequestAdapter.chatIdOf(CachedChatId(chat)),
        throwsArgumentError,
        reason: chat,
      );
    }
  });

  test("a filter, another source's chat in it passed over", () {
    final dto = BackendRequestAdapter.filterOf(
      ChatFilter(
        id: const ChatFilterId(2),
        title: 'Work',
        kinds: ChatFilterKinds.groups | ChatFilterKinds.nonContacts,
        excludeMuted: true,
        excludeArchived: true,
        always: const [CachedChatId('backend.3'), CachedChatId('ada')],
        never: const [CachedChatId('backend.4')],
        pinned: const [CachedChatId('backend.5'), CachedChatId('backend.6')],
      ),
    );

    expect(dto.toJson(), BackendPayloads.filter());
  });

  test("a chat's settings", () {
    final until = DateTime.utc(2026, 12, 25, 12);

    expect(BackendRequestAdapter.markedUnreadOf(unread: false).toJson(), {
      'marked_unread': false,
    });
    expect(BackendRequestAdapter.muteOf(ChatMute.until(until)).toJson(), {
      'muted_until': 1798200000,
    });
    expect(BackendRequestAdapter.muteOf(const ChatMute.off()).toJson(), {
      'muted_until': null,
    });
    expect(BackendRequestAdapter.folderOf(ChatFolder.archive).toJson(), {
      'folder': 1,
    });
    expect(BackendRequestAdapter.folderOf(ChatFolder.main).toJson(), {
      'folder': 0,
    });
  });

  test('how a chat is deleted, and the kinds of the notification settings', () {
    expect(ChatDeletion.values.map(BackendRequestAdapter.deletionOf).toSet(), {
      'for_me',
      'for_everyone',
      'leave',
    });
    expect(ChatKind.values.map(BackendRequestAdapter.notifyKindOf).toSet(), {
      'direct',
      'group',
      'channel',
    });
  });
}
