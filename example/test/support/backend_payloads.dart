/// The backend's answers as its functions send them, key for key: the Edge
/// Functions' (`supabase/functions/_shared/protocol.ts`, `chat_entry.ts`,
/// `errors.ts`) and the database's (`message_json`, `presence_status`,
/// `notify_settings_json`). The keys the app does not read are kept, so the
/// decoding is seen to pass over them.
abstract final class BackendPayloads {
  /// 2020-03-02T00:19:16Z, in Unix seconds.
  static const int time = 1583108356;

  /// A message, as every function sends one.
  static Map<String, dynamic> message(
    int id, {
    String content = 'hello',
    int sender = 2,
    int flags = 0,
    Map<String, dynamic>? extra,
    String? clientMessageId,
  }) => {
    'id': id,
    'chat_id': 1,
    'sender_id': sender,
    'created_at': time,
    'updated_at': time + 60,
    'kind': 0,
    'flags': flags,
    'reply_to_id': null,
    'content': content,
    'rich_content': null,
    'extra': extra,
    'client_message_id': clientMessageId,
  };

  /// `load_chat`'s answer.
  static Map<String, dynamic> loadedChat({int? newest = 10004}) => {
    'chat': {
      'id': 1,
      'kind': 1,
      'parent_id': null,
      'created_at': time,
      'updated_at': time,
      'title': 'Demo',
      'avatar_url': null,
      'last_message': newest == null
          ? null
          : {
              'id': newest,
              'sender_id': 1,
              'created_at': time,
              'kind': 0,
              'flags': 0,
              'content_preview': 'hello',
            },
      'unread_count': 53,
      'member_count': 1,
    },
  };

  /// `load_messages`' answer.
  static Map<String, dynamic> messages(List<Map<String, dynamic>> messages) => {
    'messages': messages,
    'has_more': false,
    'has_older': true,
    'has_newer': false,
    'oldest_id': 1,
    'newest_id': 70,
    'requested_from': 64,
    'requested_to': 127,
  };

  /// `changes_since`'s answer: a delete, a message changed, and one the
  /// server keeps as a tombstone.
  static Map<String, dynamic> changes() => {
    'changes': [
      {'id': 3, 'deleted': true},
      {'id': 4, 'deleted': false, 'message': message(4, content: 'edited')},
      {'id': 5, 'deleted': false, 'message': message(5, content: '', flags: 2)},
    ],
    'cursor': '1583108356000000:5',
    'too_far': false,
  };

  /// `get_read_state`'s answer.
  static Map<String, dynamic> readState(int? mark) => {
    'chat_id': 1,
    'user_id': 1,
    'last_read_message_id': mark,
    'updated_at': mark == null ? null : time,
  };

  /// An Edge Function's `error` object.
  static Map<String, dynamic> error(String slug, {int retryAfterMs = 0}) => {
    'code': 5000,
    'slug': slug,
    'message': 'words',
    'retry_after_ms': retryAfterMs,
    'extra': null,
  };

  /// The settings RPCs' answer.
  static Map<String, dynamic> notifySettings() => {
    'direct': {'muted_until': null, 'preview': true},
    'group': {'muted_until': 4102444800, 'preview': true},
    'channel': {'muted_until': null, 'preview': false},
  };

  /// A chat filter.
  static Map<String, dynamic> filter() => {
    'id': 2,
    'title': 'Work',
    'include_kinds': ['non_contacts', 'groups'],
    'exclude_muted': true,
    'exclude_read': false,
    'exclude_archived': true,
    'always': [3],
    'never': [4],
    'pinned': [5, 6],
  };
}
