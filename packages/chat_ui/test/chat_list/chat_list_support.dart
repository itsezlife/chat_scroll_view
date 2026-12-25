import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_md/flutter_md.dart';
import 'package:flutter_test/flutter_test.dart';

/// Noon on a Wednesday, local: "now" for every dated row.
final DateTime chatListNow = DateTime(2026, 12, 9, 12);

/// Minutes before [chatListNow].
DateTime minutesAgo(int minutes) =>
    chatListNow.subtract(Duration(minutes: minutes));

/// The id of chat [n].
CachedChatId chatId(int n) => CachedChatId('chat.$n');

/// A summary of chat [n] whose top message is [ago] minutes old.
ChatSummary chat(
  int n, {
  String? title,
  int ago = 1,
  ChatKind kind = ChatKind.direct,
  String sender = 'Ann',
  String preview = 'hello',
  MessagePreview? content,
  bool outgoing = false,
  int topId = 10,
  int unread = 0,
  int mentions = 0,
  int readOutbox = 0,
  bool markedUnread = false,
  int? pinned,
  bool muted = false,
  ChatFolder folder = ChatFolder.main,
  ChatDraft? draft,
  bool noTop = false,
}) => ChatSummary(
  chat: chatId(n),
  title: title ?? 'Chat $n',
  kind: kind,
  topMessage: noTop
      ? null
      : ChatTopMessage(
          id: topId,
          sender: sender,
          date: minutesAgo(ago),
          preview: content ?? MessagePreview.text(preview),
          outgoing: outgoing,
        ),
  unreadCount: unread,
  unreadMentions: mentions,
  readOutboxMaxId: readOutbox,
  markedUnread: markedUnread,
  pinnedRank: pinned,
  muted: muted,
  folder: folder,
  draft: draft,
);

/// A cached message [id] of the server's, [ago] minutes old.
CachedMessage message(int id, {int ago = 0}) => CachedMessage(
  id: id,
  sender: 'peer',
  createdAt: minutesAgo(ago),
  updatedAt: minutesAgo(ago),
  body: 'b',
);

/// The headless chat list over fakes, its data source and controller, and
/// the device's copy to start from.
final class ChatListRig {
  ChatListRig._({
    required int pageSize,
    required ChatFolder folder,
    FutureOr<void> Function(ChatSummary chat)? onOpen,
    FutureOr<void> Function()? onOpenArchive,
  }) {
    engine = SyncEngine(source: source, store: store);
    list = ChatList(
      engine: engine,
      store: store,
      source: source,
      pageSize: pageSize,
    );
    data = SyncChatListDataSource(list);
    controller = ChatListController(
      folder: folder,
      onOpen: onOpen,
      onOpenArchive: onOpenArchive,
    );
  }

  /// A rig whose device copy holds [cached] and whose server holds
  /// [server]; [pageSize] chats a page; opening through [onOpen] and
  /// [onOpenArchive].
  static Future<ChatListRig> create({
    List<ChatSummary> cached = const [],
    List<ChatSummary> server = const [],
    int pageSize = 100,
    ChatFolder folder = ChatFolder.main,
    FutureOr<void> Function(ChatSummary chat)? onOpen,
    FutureOr<void> Function()? onOpenArchive,
  }) async {
    final rig = ChatListRig._(
      pageSize: pageSize,
      folder: folder,
      onOpen: onOpen,
      onOpenArchive: onOpenArchive,
    );
    server.forEach(rig.source.putChat);
    if (cached.isNotEmpty) {
      await rig.store.apply(
        SyncApplication(
          state: SyncState(pts: 0, date: chatListNow),
          chats: cached,
        ),
      );
    }
    return rig;
  }

  /// The server.
  final FakeSyncSource source = FakeSyncSource(date: chatListNow);

  /// The device's copy.
  final FakeSyncStore store = FakeSyncStore();

  /// The engine.
  late final SyncEngine engine;

  /// The headless list.
  late final ChatList list;

  /// The list's data.
  late final SyncChatListDataSource data;

  /// The controller.
  late final ChatListController controller;

  /// The chats of the folder shown, in order.
  List<CachedChatId> get order => [
    for (final summary in data.chatsIn(controller.folder)) summary.chat,
  ];

  /// Disposes everything, the controller first.
  void dispose() {
    controller.dispose();
    data.dispose();
    list.dispose();
    engine.dispose();
  }
}

/// [child] under the chrome's scopes (light palette, [strings]) at
/// [width] × [height], text scaled by [textScale].
Widget chatListHost(
  Widget child, {
  ChromeStrings? strings,
  double width = 400,
  double height = 700,
  double textScale = 1,
}) => MaterialApp(
  // Over the navigator: a menu's overlay entry reads it too.
  builder: (context, child) =>
      ChromeThemeScope(palette: const ChromePalette.light(), child: child!),
  home: ChromeStringsScope(
    strings: strings ?? ChromeStringsPresets.english,
    child: ChromeTextRoot(
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            size: Size(width, height),
            textScaler: TextScaler.linear(textScale),
            alwaysUse24HourFormat: true,
          ),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, height: height, child: child),
          ),
        ),
      ),
    ),
  ),
);

/// Opens nothing, counting the opens; [hold] keeps each open running until
/// completed.
final class OpenLog {
  /// The chats opened, in order.
  final List<CachedChatId> opened = [];

  /// The open running, when held.
  Completer<void>? running;

  /// Whether opens are held.
  bool hold = false;

  /// The opener a list takes.
  FutureOr<void> open(ChatSummary summary) {
    opened.add(summary.chat);
    if (!hold) return null;
    return (running = Completer<void>()).future;
  }
}

/// The preview line (or one paragraph of it) whose drawn words are [text]:
/// the markdown the row hands the engine.
Finder previewText(String text) => find.byWidgetPredicate(
  (widget) => widget is MarkdownWidget && widget.markdown.markdown == text,
  description: 'the preview "$text"',
);
