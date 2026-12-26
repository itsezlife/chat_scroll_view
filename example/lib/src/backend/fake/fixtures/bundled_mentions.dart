import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';

/// Whom and what a message of the bundled chats may name.
abstract final class BundledMentions {
  /// The users, by the ids the messages name them with.
  static const List<SeedHandle> users = [
    (id: 'u1', name: 'Alice Smith', username: 'alice'),
    (id: 'u2', name: 'Alan Turing', username: 'alan'),
    (id: 'u3', name: 'Dana Lee', username: null),
    (id: 'u4', name: 'Boris Ivanov', username: 'boris'),
  ];

  /// The tags the chat of the bundled messages names.
  static const List<String> tags = ['tasks', 'tabletop', 'travel', 'design'];
}
