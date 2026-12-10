import 'package:chat_scroll_view/src/chat_list/chat_list_actions.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_commands.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_data_source.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_local_changes.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatSummary;

/// [ChatListCommands] with no server: the commands of
/// [OptimisticChatListCommands] over an in-memory list ([data]), every
/// write recorded in [writes] and left unsettled until the test calls
/// [settle] (or sets the server's list, [serverChats]).
final class FakeChatListCommands extends OptimisticChatListCommands {
  /// Commands over [chats] under [policy].
  factory FakeChatListCommands(
    List<ChatSummary> chats, {
    ChatListActionPolicy policy = const ChatListActionPolicy(),
  }) {
    final local = ChatListLocalChanges();
    final data = FakeChatListData(chats, local: local);
    final writes = <(CachedChatId, ChatListWrite)>[];
    final orders = <(ChatFolder, List<CachedChatId>)>[];
    return FakeChatListCommands._(
      data: data,
      local: local,
      writes: writes,
      orders: orders,
      policy: policy,
    );
  }

  FakeChatListCommands._({
    required FakeChatListData super.data,
    required super.local,
    required this.writes,
    required this.orders,
    required super.policy,
  }) : super(
         write: (chat, write) => writes.add((chat, write)),
         writePinnedOrder: (folder, order) => orders.add((folder, order)),
       );

  /// What the commands told the server, in order.
  final List<(CachedChatId, ChatListWrite)> writes;

  /// The pinned orders the commands told the server, in order.
  final List<(ChatFolder, List<CachedChatId>)> orders;

  /// The list as shown.
  FakeChatListData get fakeData => data as FakeChatListData;

  /// The server's chats from now on (the local changes shown over them).
  set serverChats(List<ChatSummary> chats) => fakeData.server = chats;

  /// The server answered [chat]'s [write]: [applied] or refused.
  void settle(CachedChatId chat, ChatListWrite write, {bool applied = true}) =>
      local.settle(chat, write.slot, applied: applied);

  /// The server answered [folder]'s pinned order: [applied] or refused.
  void settleOrder(ChatFolder folder, {bool applied = true}) =>
      local.settlePinnedOrder(folder, applied: applied);
}

/// An in-memory [ChatListDataSource]: the server's chats ([server]) with
/// [local]'s changes over them.
final class FakeChatListData extends ChatListDataSource {
  /// The list of [server], with [local] over it.
  FakeChatListData(List<ChatSummary> server, {required this.local})
    : _$server = server {
    local.addListener(_show);
    _show();
  }

  /// The changes over the server's chats.
  final ChatListLocalChanges local;

  List<ChatSummary> _$server;

  /// The server's chats.
  List<ChatSummary> get server => _$server;
  set server(List<ChatSummary> chats) {
    _$server = chats;
    _show();
  }

  void _show() => putChats(local.apply(_$server));

  @override
  Future<void> readCached() async {}

  @override
  Future<bool> readPage() async => false;

  @override
  void dispose() {
    local.removeListener(_show);
    super.dispose();
  }
}
