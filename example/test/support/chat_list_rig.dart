import 'dart:convert';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_list_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_action_log.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_settings.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_entry.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_stores.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show PeekController;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// The chat list's session over a fake server and a real action log whose
/// sends stay on their way, with what it asked of the app recorded.
final class ChatListRig {
  ChatListRig._();

  /// A rig whose server and device both hold [chats], with [folders] and
  /// the device's flags as given; torn down with the test.
  static Future<ChatListRig> create({
    List<ChatSummary> chats = const [],
    List<ChatFilter> folders = const [],
    bool archiveHidden = false,
    bool archiveHintShown = true,
    bool archiveHelpShown = false,
  }) async {
    final rig = ChatListRig._();
    chats.forEach(rig.source.putChat);
    rig.source.userFilters = ChatFilters(folders);
    final engine = rig.engine = SyncEngine(
      source: rig.source,
      store: rig.store,
    );
    addTearDown(engine.dispose);
    if (chats.isNotEmpty) {
      await rig.store.apply(
        SyncApplication(
          state: SyncState(pts: 0, date: _now),
          chats: chats,
          filters: ChatFilters(folders),
        ),
      );
    }
    final list = ChatList(engine: engine, store: rig.store, source: rig.source);
    addTearDown(list.dispose);
    rig.dependencies = await dependenciesOver(
      chatList: list,
      local: rig.local,
      transfers: rig.transfers,
      settled: rig._$settled,
      server: rig.server,
      unsent: ChatListUnsent(
        statusOf: (_) => null,
        tops: () => rig.tops.value,
        wasSent: rig.sent.contains,
        changes: rig.tops,
      ),
    );
    await rig.dependencies.stores.archiveHidden.set(archiveHidden);
    await rig.dependencies.stores.archiveHintShown.set(archiveHintShown);
    await rig.dependencies.stores.archiveHelpShown.set(archiveHelpShown);
    return rig;
  }

  /// The parts of a chat list over [chatList], everything else a fake or
  /// empty; torn down with the test.
  static Future<ChatListDependencies> dependenciesOver({
    required ChatList chatList,
    required ChatListUnsent unsent,
    ChatListLocalChanges? local,
    FakeOutboxTransfers? transfers,
    List<void Function(ActionSettlement settlement)>? settled,
    AccountCommands? server,
    ChatCapabilities Function(ChatListEntry entry)? capabilitiesOf,
  }) async {
    final listeners = settled ?? [];
    final outbox = ChatOutbox<Object>(
      transfers: transfers ?? FakeOutboxTransfers(),
      codec: const _NoPayloads(),
      itemOf: (_, _) => throw UnsupportedError('Nothing is sent here'),
      idStrategyOf: (_) => throw UnsupportedError('Nothing is sent here'),
      rowOf: (_, _) => throw UnsupportedError('Nothing is sent here'),
      onSent: (_) {},
    );
    final actions = outbox.actions(
      onSettled: (settlement) {
        for (final listener in [...listeners]) {
          listener(settlement);
        }
      },
    );
    final storage = FakeKeyValueStore();
    final changes = local ?? ChatListLocalChanges();
    final hidden = await ChatListSettings.archiveHidden.load(storage);
    final hint = await ChatListSettings.archiveHintShown.load(storage);
    final help = await ChatListSettings.archiveHelpShown.load(storage);
    final swipe = await ChatListSettings.swipeAction.load(storage);
    addTearDown(() {
      actions.dispose();
      outbox.dispose();
      changes.dispose();
    });
    return ChatListDependencies(
      chatList: chatList,
      localChanges: changes,
      actionLog: ChatListActionLog(
        actions: actions,
        addSettledListener: listeners.add,
        removeSettledListener: listeners.remove,
      ),
      accountCommands: server ?? AccountCommands$Answering(),
      unsent: unsent,
      capabilitiesOf: capabilitiesOf ?? (_) => const ChatCapabilities(),
      isSaved: (chat) => chat == saved,
      stores: ChatListStores(
        archiveHidden: hidden,
        archiveHintShown: hint,
        archiveHelpShown: help,
        swipeAction: swipe,
      ),
      peeks: PeekController(),
      connection: ValueNotifier(ConnectionStatus.online),
    );
  }

  static final DateTime _now = DateTime.utc(2026, 12, 9, 12);

  /// The user's own saved chat.
  static const ChatId saved = ChatId('chat.saved');

  /// The id of chat [n].
  static ChatId id(int n) => ChatId('chat.$n');

  /// Chat [n], older the higher [n] is.
  static ChatSummary chat(
    int n, {
    ChatKind kind = ChatKind.direct,
    int unread = 0,
    bool markedUnread = false,
    int? pinned,
    bool muted = false,
    ChatFolder folder = ChatFolder.main,
  }) => ChatSummary(
    chat: id(n),
    title: 'Chat $n',
    kind: kind,
    topMessage: top(10, minutes: n),
    unreadCount: unread,
    markedUnread: markedUnread,
    pinnedRank: pinned,
    muted: muted,
    folder: folder,
  );

  /// Message [id], [minutes] old.
  static ChatTopMessage top(int id, {int minutes = 0, bool outgoing = false}) =>
      ChatTopMessage(
        id: id,
        sender: 'Ann',
        date: _now.subtract(Duration(minutes: minutes)),
        preview: MessagePreview.text('hello'),
        outgoing: outgoing,
      );

  /// The server.
  final FakeSyncSource source = FakeSyncSource(date: _now);

  /// The device's copy.
  final FakeSyncStore store = FakeSyncStore();

  /// The engine; launched by a test that appends to the log.
  late final SyncEngine engine;

  /// The journal of the action log.
  final FakeOutboxTransfers transfers = FakeOutboxTransfers();

  /// The account's server, for the folders' changes.
  final AccountCommands$Answering server = AccountCommands$Answering();

  /// The user's unconfirmed changes.
  final ChatListLocalChanges local = ChatListLocalChanges();

  /// The unsent messages by chat.
  final ValueNotifier<Map<ChatId, ChatTopMessage>> tops = ValueNotifier({});

  /// The chats whose last unsent message was sent.
  final Set<ChatId> sent = {};

  /// Where the session sent the user.
  final ChatListNavigation$Recording navigation =
      ChatListNavigation$Recording();

  /// The outcomes no caller waited for.
  final List<ChatListOutcome> outcomes = [];

  final List<void Function(ActionSettlement settlement)> _$settled = [];

  /// How many follow the action log's ends.
  int get settledListeners => _$settled.length;

  /// The parts the session is over.
  late final ChatListDependencies dependencies;

  /// The kinds of the actions put in the log so far, in order.
  List<PendingActionKind> get written => [
    for (final request in transfers.requests)
      const PendingActionRecordCodec()
          .decode(Uint8List.fromList(request.payload))
          .kind,
  ];

  /// The session of [folder], started, its chats read.
  Future<ChatListSession> open([ChatFolder folder = ChatFolder.main]) async {
    final session = start(folder);
    await pumpEventQueue();
    return session;
  }

  /// The session of [folder], started, its chats not read yet.
  ChatListSession start([ChatFolder folder = ChatFolder.main]) {
    final session =
        ChatListSession(dependencies, navigation: navigation, folder: folder)
          ..addOutcomeListener(outcomes.add)
          ..start();
    addTearDown(session.dispose);
    return session;
  }
}

/// Records where a session sends the user; a page opened stays open until
/// the test ends it.
final class ChatListNavigation$Recording implements ChatListNavigation {
  /// Everything asked, in order: `open <chat>`, `archive`, `close <chats>`.
  final List<String> asked = [];

  /// What the archive's page answers.
  Set<CachedChatId>? archiveAnswer;

  @override
  Future<void>? openChat(ChatSummary chat) {
    asked.add('open ${chat.chat.value}');
    return Future<void>.value();
  }

  @override
  Future<Set<CachedChatId>?> openArchive() async {
    asked.add('archive');
    return archiveAnswer;
  }

  @override
  void closeArchive(Set<CachedChatId> unarchived) => asked.add(
    'close ${[for (final chat in unarchived) chat.value].join(' ')}',
  );
}

/// A server that answers every command with [outcome].
final class AccountCommands$Answering implements AccountCommands {
  /// The server.
  AccountCommands$Answering([
    this.outcome = const AccountCommandOutcome.done(),
  ]);

  /// What it answers from now on.
  AccountCommandOutcome outcome;

  @override
  Future<AccountCommandOutcome>? chatState(
    ChatId chatId,
    ChatAction action,
  ) async => outcome;

  @override
  Future<AccountCommandOutcome> filter(ChatFilterWrite write) async => outcome;

  @override
  Future<AccountCommandOutcome> contact(
    ChatSummary chat, {
    required bool contact,
  }) async => outcome;

  @override
  Future<AccountCommandOutcome> draft(ChatId chatId, RichText? text) async =>
      outcome;

  @override
  Future<AccountCommandOutcome> reactionsSeen(ChatId chatId) async => outcome;
}

final class _NoPayloads extends OutgoingPayloadCodec<Object> {
  const _NoPayloads();

  @override
  Converter<Object, Uint8List> get encoder =>
      throw UnsupportedError('Nothing is sent here');

  @override
  Converter<Uint8List, Object> get decoder =>
      throw UnsupportedError('Nothing is sent here');
}
