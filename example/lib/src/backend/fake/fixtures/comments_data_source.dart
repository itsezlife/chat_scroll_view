import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_chat_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/placed_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/backend/fake/platform/asset_text.dart'
    as environment_specific;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/chat_body_markdown.dart';
import 'package:chat_ui/chat_ui.dart' show ChatMessageArchive;
import 'package:flutter/foundation.dart' show compute;

/// Manifest for asset-based chat data.
class CommentsManifest {
  CommentsManifest._({
    required this.title,
    required this.totalMessages,
    required this.chunkSize,
    required this.chunks,
    required this.senders,
  });

  /// Parses the `manifest.json` shipped with pre-chunked comment assets.
  factory CommentsManifest.fromJson(Map<String, Object?> json) =>
      CommentsManifest._(
        title: json['title']! as String,
        totalMessages: json['totalMessages']! as int,
        chunkSize: json['chunkSize']! as int,
        chunks: (json['chunks']! as List<Object?>).cast<String>(),
        senders: (json['senders']! as List<Object?>).cast<String>(),
      );

  /// Human-readable title shown in the demo app bar.
  final String title;

  /// Total message count across all chunk files — ids run `0..totalMessages-1`.
  final int totalMessages;

  /// Maximum messages per asset file; used to map message ids → chunk index.
  final int chunkSize;

  /// Filenames of JSON chunk files relative to the asset prefix.
  final List<String> chunks;

  /// Distinct sender labels referenced by messages in the dataset.
  final List<String> senders;
}

/// Data source that loads pre-chunked JSON assets (e.g. GitHub issues).
///
/// Each chunk file contains up to [ChatScrollChunk.kSize] messages as JSON:
/// ```json
/// [{"id": 0, "sender": "user", "content": "...", "createdAt": "..."}]
/// ```
///
/// A chunk's bodies pass through [ChatBodyMarkdown.received] when the chunk is
/// loaded, once per message: a body with no link-class entity is detected
/// there (host-invoked, never on paint — ADR 017). [sendMessage] and
/// [editMessage] take the body the composer already detected and encoded
/// ([ChatBodyMarkdown.send]) and store it as given.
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
  CommentsDataSource._({
    required this.manifest,
    required this.assetPrefix,
    required this.fetchDelay,
    required this.maxCachedChunks,
    required List<String> tailBodies,
    required List<DemoMediaMessage> tailMedia,
    List<String> closingBodies = const [],
    String? closingSender,
  }) {
    final total =
        manifest.totalMessages +
        tailBodies.length +
        tailMedia.length +
        closingBodies.length;
    _$shipped = total;
    final baseTime = DateTime.now();
    for (var i = 0; i < tailBodies.length; i++) {
      final id = manifest.totalMessages + i;
      final sender = manifest.senders[i % manifest.senders.length];
      _tailOverrides[id] = UserChatMessage(
        id: id,
        sender: sender,
        senderId: AccountSession$Fake.idOf(sender),
        createdAt: baseTime,
        updatedAt: baseTime,
        content: ChatBodyMarkdown.received(tailBodies[i]),
      );
    }
    for (var i = 0; i < tailMedia.length; i++) {
      final id = manifest.totalMessages + tailBodies.length + i;
      _tailOverrides[id] = tailMedia[i].toMessage(
        id: id,
        sender:
            manifest.senders[(tailBodies.length + i) % manifest.senders.length],
        time: baseTime,
      );
    }
    for (var i = 0; i < closingBodies.length; i++) {
      final id =
          manifest.totalMessages + tailBodies.length + tailMedia.length + i;
      final sender =
          closingSender ?? manifest.senders[id % manifest.senders.length];
      _tailOverrides[id] = UserChatMessage(
        id: id,
        sender: sender,
        senderId: AccountSession$Fake.idOf(sender),
        createdAt: baseTime,
        updatedAt: baseTime,
        content: ChatBodyMarkdown.received(closingBodies[i]),
      );
    }
    if (total > 0) {
      seedBoundaries(
        oldestKnownId: 0,
        newestKnownId: total - 1,
        reachedOldest: true,
        reachedNewest: true,
      );
    }
  }

  /// The source of one demo chat of the list: [history] over the comments
  /// of [manifest] (already read), the media messages of [tailMedia] after
  /// them, then the history's closing messages; a history of the user's own
  /// ([DemoChatHistory.ownBy]) has no comments, and every message is
  /// theirs.
  factory CommentsDataSource.demoChat(
    CommentsManifest manifest,
    DemoChatHistory history, {
    List<DemoMediaMessage> tailMedia = const [],
    String assetPrefix = 'assets/comments',
    Duration fetchDelay = const Duration(milliseconds: 120),
    int maxCachedChunks = 32,
  }) {
    final own = history.ownBy;
    return CommentsDataSource._(
      manifest: switch (own) {
        final user? => CommentsManifest._(
          title: manifest.title,
          totalMessages: 0,
          chunkSize: manifest.chunkSize,
          chunks: const [],
          senders: [user],
        ),
        null => manifest,
      },
      assetPrefix: assetPrefix,
      fetchDelay: fetchDelay,
      maxCachedChunks: maxCachedChunks,
      tailBodies: const [],
      tailMedia: own == null ? tailMedia : history.ownMedia(tailMedia),
      closingBodies: history.closing,
      closingSender: own ?? history.closingSender,
    );
  }

  /// Load manifest and return a ready-to-use data source.
  ///
  /// [tailBodies] follow the comments as the newest messages, one each,
  /// then [tailMedia], the media messages, one each.
  static Future<CommentsDataSource> load({
    List<String> tailBodies = const [],
    List<DemoMediaMessage> tailMedia = const [],
    String assetPrefix = 'assets/comments',
    Duration fetchDelay = const Duration(milliseconds: 120),
    int maxCachedChunks = 32,
  }) async {
    final raw = await _loadString('$assetPrefix/manifest.json');
    final json = jsonDecode(raw) as Map<String, Object?>;
    final manifest = CommentsManifest.fromJson(json);
    return CommentsDataSource._(
      manifest: manifest,
      assetPrefix: assetPrefix,
      fetchDelay: fetchDelay,
      maxCachedChunks: maxCachedChunks,
      tailBodies: tailBodies,
      tailMedia: tailMedia,
    );
  }

  /// Reads the comments' manifest.
  static Future<CommentsManifest> readManifest({
    String assetPrefix = 'assets/comments',
  }) async => CommentsManifest.fromJson(
    jsonDecode(await _loadString('$assetPrefix/manifest.json'))
        as Map<String, Object?>,
  );

  /// The newest message the source shipped with, or null for none.
  IChatMessage? get shippedNewest => _tailOverrides[_$shipped - 1];

  /// On native — loads from bundled assets via rootBundle.
  /// On web — fetches on demand via HTTP (assets excluded from service worker).
  static Future<String> _loadString(String assetPath) =>
      environment_specific.$loadAssetText(assetPath);

  /// Parsed manifest describing chunk layout and metadata.
  final CommentsManifest manifest;

  /// Root folder for manifest and chunk JSON (e.g. `assets/comments`).
  final String assetPrefix;

  /// Artificial latency applied to every [fetchRange] but the first, for
  /// demo realism.
  final Duration fetchDelay;

  /// Upper bound on retained parsed chunks. Excess entries are evicted in
  /// least-recently-used order so the cache cannot grow unbounded.
  final int maxCachedChunks;

  /// LRU cache of parsed asset chunks (insertion order = access order).
  final LinkedHashMap<int, List<IChatMessage>> _chunkCache =
      LinkedHashMap<int, List<IChatMessage>>();

  /// Messages past [CommentsManifest.totalMessages]: the load's tail bodies
  /// and those created via [sendMessage].
  /// Survives engine LRU eviction so [fetchRange] can re-serve them.
  final Map<int, IChatMessage> _tailOverrides = <int, IChatMessage>{};

  // How many messages the source shipped with: ids below it are its own
  // history, which the server's kept changes apply to.
  late final int _$shipped;

  /// How many messages the source shipped with (its own history, ids
  /// `0..shippedCount - 1`): the demo server's counter of a chat starts
  /// after them.
  int get shippedCount => _$shipped;

  HistoryChanges _$history = HistoryChanges();

  @override
  void followHistoryChanges(HistoryChanges changes) {
    _$history = changes;
    if (_$shipped <= 0) return;
    switch (changes.keptSpan(0, _$shipped - 1)) {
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

  // The messages of `[fromId, toId]` from the asset chunks and the sends;
  // with [preferHeld] a row the engine holds wins over its asset, and with
  // [inPlace] a chunk not parsed yet is parsed on this isolate.
  Future<List<IChatMessage>> _read(
    int fromId,
    int toId, {
    bool preferHeld = false,
    bool inPlace = false,
  }) async {
    final upper =
        newestKnownId ??
        (manifest.totalMessages > 0 ? manifest.totalMessages - 1 : -1);
    if (upper < 0) return const [];

    final lo = fromId < 0 ? 0 : fromId;
    final hi = toId > upper ? upper : toId;
    if (hi < lo) return const [];

    final result = <IChatMessage>[];
    final assetLast = manifest.totalMessages - 1;

    // Seeded asset range (ids that exist in chunk JSON files).
    if (manifest.totalMessages > 0 && lo <= assetLast) {
      final assetLo = lo;
      final assetHi = hi < assetLast ? hi : assetLast;
      final firstAssetChunk = assetLo ~/ manifest.chunkSize;
      final lastAssetChunk = assetHi ~/ manifest.chunkSize;

      for (var ac = firstAssetChunk; ac <= lastAssetChunk; ac++) {
        final messages = await _loadAssetChunk(ac, inPlace: inPlace);
        for (final msg in messages) {
          if (msg.id < assetLo || msg.id > assetHi) continue;
          if (_isLocallyRemoved(msg.id)) continue;
          // An edit the host placed outlives the asset's text; the server's
          // kept change applies to the asset's row.
          final placed = placedRow(msg.id) ?? _$history.apply(msg);
          if (placed == null) continue;
          result.add(preferHeld ? getMessage(msg.id) ?? placed : placed);
        }
      }
    }

    // Demo sends past the manifest — re-serve from overrides / live cache.
    for (var id = lo; id <= hi; id++) {
      if (id < manifest.totalMessages) continue;
      if (_isLocallyRemoved(id)) continue;
      final cached = getMessage(id);
      if (cached != null) {
        result.add(cached);
        continue;
      }
      // A row the host placed (a send, a delivery, the history after a
      // restart) outlives the chunk's eviction.
      if (placedRow(id) case final placed?) {
        result.add(placed);
        continue;
      }
      final override = switch (_tailOverrides[id]) {
        final shipped? when id < _$shipped => _$history.apply(shipped),
        final sent => sent,
      };
      if (override != null) result.add(override);
    }

    return result;
  }

  Future<List<IChatMessage>> _loadAssetChunk(
    int assetChunkIndex, {
    bool inPlace = false,
  }) async {
    // Cache hit — re-promote to most-recently-used.
    final cached = _chunkCache.remove(assetChunkIndex);
    if (cached != null) {
      _chunkCache[assetChunkIndex] = cached;
      return cached;
    }

    if (assetChunkIndex >= manifest.chunks.length) return const [];

    final fileName = manifest.chunks[assetChunkIndex];
    final raw = await _loadString('$assetPrefix/$fileName');
    // Off the UI thread: detecting and parsing a chunk's bodies took longer
    // than a frame, in the middle of the scroll that reached the chunk. The
    // open's window is parsed in place: no scroll runs yet, and the chat
    // waits on it, so a spawn would only add to that wait.
    final messages = inPlace
        ? _parseChunk((raw, DateTime.now()))
        : await compute(_parseChunk, (
            raw,
            DateTime.now(),
          ), debugLabel: 'comments chunk $assetChunkIndex');

    _chunkCache[assetChunkIndex] = messages;
    // Evict least-recently-used entries until within bound.
    while (_chunkCache.length > maxCachedChunks) {
      _chunkCache.remove(_chunkCache.keys.first);
    }
    return messages;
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
    _tailOverrides[id] = message;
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
    ids.forEach(_tailOverrides.remove);
    super.removeMessages(ids, reason: reason ?? 'demo-delete');
  }

  bool _isLocallyRemoved(int id) => pendingRemovalIds.contains(id);
}

/// The messages of a chunk file's [raw] JSON, bodies detected and parsed;
/// a message with no time takes the base time.
List<IChatMessage> _parseChunk((String, DateTime) chunk) {
  final (raw, baseTime) = chunk;
  return <IChatMessage>[
    for (final item
        in (jsonDecode(raw) as List<Object?>).cast<Map<String, Object?>>())
      UserChatMessage(
        id: item['id']! as int,
        sender: item['sender']! as String,
        senderId: AccountSession$Fake.idOf(item['sender']! as String),
        createdAt:
            DateTime.tryParse(item['createdAt'] as String? ?? '') ?? baseTime,
        updatedAt:
            DateTime.tryParse(item['createdAt'] as String? ?? '') ?? baseTime,
        // Receive fallback — once, when the message model is made.
        content: ChatBodyMarkdown.received(item['content'] as String? ?? ''),
      ),
  ];
}
