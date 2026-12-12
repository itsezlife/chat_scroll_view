import 'package:chat_scroll_view/src/chat_list/chat_list_actions.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_commands.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_data_source.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_local_changes.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFilters, ChatFolder, ChatSummary;

/// [ChatListCommands] with no server: the commands of
/// [OptimisticChatListCommands] over an in-memory list ([data]), every
/// write recorded in [writes] (a filter's in [filterWrites]) and left
/// unsettled until the test calls [settle] / [settleFilters] (or sets the
/// server's list, [serverChats], or its filters, [serverFilters]).
final class FakeChatListCommands extends OptimisticChatListCommands {
  /// Commands over [chats] under [policy].
  factory FakeChatListCommands(
    List<ChatSummary> chats, {
    ChatFilters filters = ChatFilters.empty,
    ChatListActionPolicy policy = const ChatListActionPolicy(),
  }) {
    final local = ChatListLocalChanges();
    final data = FakeChatListData(chats, local: local, filters: filters);
    final writes = <(CachedChatId, ChatListWrite)>[];
    final orders = <(ChatFolder, List<CachedChatId>)>[];
    final filterWrites = <ChatFilterWrite>[];
    return FakeChatListCommands._(
      data: data,
      local: local,
      writes: writes,
      orders: orders,
      filterWrites: filterWrites,
      policy: policy,
    );
  }

  FakeChatListCommands._({
    required FakeChatListData super.data,
    required super.local,
    required this.writes,
    required this.orders,
    required this.filterWrites,
    required super.policy,
  }) : super(
         write: (chat, write) => writes.add((chat, write)),
         writePinnedOrder: (folder, order) => orders.add((folder, order)),
         writeFilter: filterWrites.add,
       );

  /// The filter writes the commands told the server, in order.
  final List<ChatFilterWrite> filterWrites;

  /// The server's chat filters from now on (the local ones shown over
  /// them).
  set serverFilters(ChatFilters filters) => fakeData.serverFilters = filters;

  /// The server answered one filter write: [applied] or refused.
  void settleFilters({bool applied = true}) =>
      local.settleFilters(applied: applied);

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
  FakeChatListData(
    List<ChatSummary> server, {
    required this.local,
    ChatFilters filters = ChatFilters.empty,
  }) : _$server = server,
       _$serverFilters = filters {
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

  ChatFilters _$serverFilters;

  /// The server's chat filters.
  ChatFilters get serverFilters => _$serverFilters;
  set serverFilters(ChatFilters filters) {
    _$serverFilters = filters;
    _show();
  }

  void _show() {
    putFilters(local.applyFilters(_$serverFilters));
    putChats(local.apply(_$server));
  }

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
