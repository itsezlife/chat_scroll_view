/// Who reacted, read from the demo's in-process server.
///
/// **Seam:** `DemoReactorsSource`, under the package's contract.
library;

import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_reactors_source.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';

const _thumb = Reaction.emoji('👍');
const _heart = Reaction.emoji('❤️');

void main() => ReactorsSourceContract.run(() {
  final server = DemoChatServer()..open('c', nextId: 3);
  for (final (user, reaction) in [(1, _thumb), (2, _heart), (3, _thumb)]) {
    server.react('c', 1, user: UserId(user), reactions: [reaction]);
  }
  return ReactorsSourceHarness(
    source: DemoReactorsSource(server),
    chat: const CachedChatId('c'),
    message: 1,
    reactors: server.reactorsOf('c', 1),
    unreadable: 2,
  );
});
