import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_assets.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/placed_rows.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/chat_body_markdown.dart';
import 'package:chat_ui/chat_ui.dart' show ChatMessageArchive;

/// The bundled comments (GitHub issues) as a source of their own, with no
/// server behind it: a fixture for performance harnesses and tests that mount
/// a chat without a backend. The app's chats read the same messages as the
/// in-process server's ([ChatSeed$Comments]).
///
/// [sendMessage] and [editMessage] take the body the composer already
/// detected and encoded ([ChatBodyMarkdown.send]) and store it as given.
///
/// It holds its whole history, so it is its own [ChatMessageArchive]: a scan
/// of the chat (search, the media lists) reads it without the latency
/// [fetchRange] adds for the viewport.
///
/// The window the chat opens at is the device's own ([openWindow]), as a
/// client reads the last messages it kept: read at once and parsed in
/// place, and the viewport's first fetch is answered the same way. Only
/// the pages after it pay [fetchDelay] and parse off the UI thread.
///
/// The comments and the load's tail are its shipped history: the deletes
/// and edits the chat's server keeps of them ([followHistoryChanges]) apply
/// to each row as it is read, so they outlive a restart.
class CommentsDataSource extends ChatDataSource
    with PlacedRows
    implements ChatMessageArchive, ChatOpenWindowSource, HistoryChangesSource {
  CommentsDataSource._(this._assets, this._seed, {required this.fetchDelay}) {
    if (_seed.count > 0) {
      seedBoundaries(
        oldestKnownId: 0,
        newestKnownId: _seed.count - 1,
        reachedOldest: true,
        reachedNewest: true,
      );
    }
  }

  /// Load manifest and return a ready-to-use data source.
  ///
  /// [tailBodies] follow the comments as the newest messages, one each,
  /// then [tailMedia], the media messages, one each.
  static Future<CommentsDataSource> load({
    List<String> tailBodies = const [],
    List<DemoMediaMessage> tailMedia = const [],
    String assetPrefix = CommentsAssets.defaultPrefix,
    Duration fetchDelay = const Duration(milliseconds: 120),
    int maxCachedChunks = 32,
  }) async {
    final assets = await CommentsAssets.load(
      assetPrefix: assetPrefix,
      maxCachedChunks: maxCachedChunks,
    );
    return CommentsDataSource._(
      assets,
      ChatSeed$Comments(
        assets,
        at: DateTime.now(),
        bodies: tailBodies,
        media: tailMedia,
      ),
      fetchDelay: fetchDelay,
    );
  }

  final CommentsAssets _assets;
  final ChatSeed$Comments _seed;

  /// Parsed manifest describing chunk layout and metadata.
  CommentsManifest get manifest => _assets.manifest;

  /// Artificial latency applied to every [fetchRange] but the first, for
  /// demo realism.
  final Duration fetchDelay;

  // The messages after the comments deleted here: a server that keeps the
  // delete says so itself ([followHistoryChanges]).
  final Set<int> _$removed = {};

  HistoryChanges _$history = HistoryChanges();

  @override
  void followHistoryChanges(HistoryChanges changes) {
    _$history = changes;
    if (_seed.count <= 0) return;
    switch (changes.keptSpan(0, _seed.count - 1)) {
      case (:final oldest, :final newest):
        seedBoundaries(oldestKnownId: oldest, newestKnownId: newest);
      case null:
        seedBoundaries(oldestKnownId: null, newestKnownId: null);
    }
  }

  // Whether the viewport's first fetch, the window the chat opens at, was
  // answered: it is read as the device's own, the later ones as a server's.
  bool _$firstFetchServed = false;

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async {
    if (!_$firstFetchServed) {
      _$firstFetchServed = true;
      return _read(fromId, toId, inPlace: true);
    }
    // Simulate network delay.
    await Future<void>.delayed(fetchDelay);
    return _read(fromId, toId);
  }

  /// The messages of `[fromId, toId]`, read at once and parsed in place: the
  /// open waits on them, and an isolate's spawn would be added to that wait
  /// for a chunk or two of rows.
  @override
  Future<List<IChatMessage>> openWindow(int fromId, int toId) =>
      _read(fromId, toId, preferHeld: true, inPlace: true);

  /// The messages of `[fromId, toId]` as the chat holds them now: a row the
  /// engine holds (edited, sent) before its asset or send record.
  @override
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId) =>
      _read(fromId, toId, preferHeld: true);

  // The messages of `[fromId, toId]`, shipped and sent; with [preferHeld] a
  // comment the engine holds wins over its asset, and with [inPlace] a chunk
  // not parsed yet is parsed on this isolate.
  Future<List<IChatMessage>> _read(
    int fromId,
    int toId, {
    bool preferHeld = false,
    bool inPlace = false,
  }) async {
    final from = math.max(fromId, 0);
    final to = math.min(toId, newestKnownId ?? _seed.count - 1);
    if (to < from) return const [];
    final comments = manifest.totalMessages;
    final shipped = {
      for (final message in await _seed.read(from, to, inPlace: inPlace))
        if (message.id < comments || !_$removed.contains(message.id))
          message.id: message,
    };
    // A row the host placed (a send, a delivery, an edit, the history after a
    // restart) outlives its chunk's eviction; the server's kept change
    // applies to the shipped row.
    IChatMessage? rowAt(int id) =>
        (preferHeld || id >= comments ? getMessage(id) : null) ??
        placedRow(id) ??
        switch (shipped[id]) {
          final row? => _$history.apply(row),
          null => null,
        };
    return [
      for (var id = from; id <= to; id++)
        if (!pendingRemovalIds.contains(id)) ?rowAt(id),
    ];
  }

  /// Demo integrator: send a new message at the tail via [insertMessage].
  ///
  /// Stores [content] as given: it is the body the composer sent, already
  /// detected and encoded. [payload] is the rest of what the composer sent
  /// (its link preview and `invertMedia`), kept as a received message
  /// carries it.
  UserChatMessage sendMessage({
    required String sender,
    required String content,
    Map<String, Object?> payload = const {},
  }) {
    final id = nextInsertId;
    final now = DateTime.now();
    final message = UserChatMessage(
      id: id,
      sender: sender,
      senderId: AccountSession$Fake.idOf(sender),
      createdAt: now,
      updatedAt: now,
      content: content,
      payload: payload,
    );
    insertMessage(message, reason: 'demo-send');
    return message;
  }

  /// Demo integrator: edit an existing message via [updateMessage].
  ///
  /// Stores [newContent] as given, like [sendMessage]; the message keeps its
  /// media and payload.
  void editMessage(UserChatMessage message, String newContent) {
    updateMessage(
      UserChatMessage(
        id: message.id,
        sender: message.sender,
        senderId: message.senderId,
        createdAt: message.createdAt,
        updatedAt: DateTime.now(),
        content: newContent,
        media: message.media,
        payload: message.payload,
      ),
      reason: 'demo-edit',
    );
  }

  /// Demo integrator: delete one or more messages via [removeMessages].
  @override
  void removeMessages(Iterable<int> ids, {Object? reason}) {
    _$removed.addAll(ids);
    super.removeMessages(ids, reason: reason ?? 'demo-delete');
  }
}
