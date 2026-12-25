import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_composition.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';

/// Makes the messages of a chat a harness opens.
typedef ChatFixtureLoader = Future<ChatDataSource> Function();

/// Every chat over a source of the harness's own (generated messages, the
/// bundled comments), whatever the account's server has: a performance run or
/// a test opens a chat of known messages. The rest of the open is the app's.
final class ChatRepository$Lab implements ChatRepository {
  /// Chats of the app [dependencies] make, their messages [source]'s.
  /// [outlivesLaunch] is whether they are the same conversations at the next
  /// launch; null for what the backend says of its own chats.
  const ChatRepository$Lab(
    this._dependencies, {
    required this.source,
    this.outlivesLaunch,
  });

  final Dependencies _dependencies;

  /// Makes the messages of the chat opened.
  final ChatFixtureLoader source;

  /// Whether the chats keep their place and unsent text on the device.
  final bool? outlivesLaunch;

  @override
  Future<OpenedChat> open(
    ChatId chatId, {
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
  }) =>
      ChatComposition.opening(
        session: _dependencies.backend.session,
        outbox: _dependencies.outbox,
        centerBands: _dependencies.centerBands,
        drafts: _dependencies.drafts,
        sync: _dependencies.accountSync,
      ).open(
        chatId,
        kind: kind,
        load: source,
        outlivesLaunch:
            outlivesLaunch ?? _dependencies.backend.chats.outliveLaunch,
      );
}
