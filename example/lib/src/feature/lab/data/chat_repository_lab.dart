import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_composition.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';

/// Makes the messages of a chat a harness opens.
typedef ChatFixtureLoader = Future<ChatDataSource> Function();

/// Every chat over a source of the harness's own (generated messages, the
/// bundled comments), whatever the account's server has: a performance run or
/// a test opens a chat of known messages. The rest of the open is the app's.
///
/// Only the screens given it open over the harness's source. The app also opens
/// chats with no screen (the unsent messages of an earlier run, a reply to a
/// notification), over the account's own history: a test that restarts the app
/// gives the server the history instead (`AccountSeed.histories`).
final class ChatRepository$Lab implements ChatRepository {
  /// Chats of the app's account and stores, their messages [source]'s.
  /// [outlivesLaunch] is whether they are the same conversations at the next
  /// launch; null for what the backend says of its own chats.
  const ChatRepository$Lab(
    this._dependencies, {
    required this.source,
    this.outlivesLaunch,
  });

  final ChatDependencies _dependencies;

  /// Makes the messages of the chat opened.
  final ChatFixtureLoader source;

  /// Whether the chats keep their place and unsent text on the device.
  final bool? outlivesLaunch;

  @override
  Future<OpenedChat> open(
    ChatId chatId, {
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
  }) {
    final account = _dependencies.account;
    return ChatComposition.opening(
      session: account.backend.session,
      outbox: account.outbox,
      centerBands: _dependencies.stores.centerBands,
      drafts: _dependencies.stores.drafts,
      facts: account.chatFacts,
      sync: switch (account) {
        Account$Synced(:final sync) => sync,
        Account$Unsynced() => null,
      },
    ).open(
      chatId,
      kind: kind,
      load: source,
      outlivesLaunch: outlivesLaunch ?? account.backend.chats.outliveLaunch,
    );
  }
}
