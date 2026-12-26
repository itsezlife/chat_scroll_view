import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/discussion_authors.dart';
import 'package:chat_scroll_view_example/src/backend/fake/platform/asset_bytes.dart'
    as environment_specific;
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:content_model/content_model.dart' show UserId;
import 'package:flutter/foundation.dart' show compute;

/// Manifest for asset-based chat data.
class CommentsManifest {
  CommentsManifest._({
    required this.totalMessages,
    required this.chunkSize,
    required this.chunks,
    required this.senders,
  });

  /// Reads the decoded `manifest.json` shipped with pre-chunked comment
  /// assets; anything else throws a [FormatException].
  factory CommentsManifest.fromJson(Object? json) => switch (json) {
    {
      'totalMessages': final int totalMessages,
      'chunkSize': final int chunkSize,
      'chunks': final List<Object?> chunks,
      'senders': final List<Object?> senders,
    } =>
      CommentsManifest._(
        totalMessages: totalMessages,
        chunkSize: chunkSize,
        chunks: chunks.cast<String>(),
        senders: senders.cast<String>(),
      ),
    _ => throw const FormatException('Not a manifest of the comments'),
  };

  /// Total message count across all chunk files — ids run `0..totalMessages-1`.
  final int totalMessages;

  /// Maximum messages per asset file; used to map message ids → chunk index.
  final int chunkSize;

  /// Filenames of JSON chunk files relative to the asset prefix.
  final List<String> chunks;

  /// Distinct sender labels referenced by messages in the dataset.
  final List<String> senders;
}

/// The bundled comments, read a chunk file at a time.
///
/// Each file contains up to 64 messages as JSON:
/// ```json
/// [{"id": 0, "sender": "user", "content": "...", "createdAt": "..."}]
/// ```
///
/// A chunk's bodies pass through [ChatBodyMarkdown.received] when the chunk is
/// loaded, once per message: a body with no link-class entity is detected
/// there (host-invoked, never on paint, ADR 017).
///
/// The files name each author; the import gives a message its sender's id
/// ([DiscussionAuthors.idsOf]).
final class CommentsAssets {
  /// The comments [manifest] lists under [assetPrefix], imported for the user
  /// [self], at most [maxCachedChunks] of its files kept parsed.
  CommentsAssets(
    this.manifest, {
    required UserId self,
    this.assetPrefix = defaultPrefix,
    this.maxCachedChunks = 32,
  }) : _ids = DiscussionAuthors.idsOf(manifest.senders, self: self);

  /// Reads the manifest under [assetPrefix], then the comments as asked.
  static Future<CommentsAssets> load({
    required UserId self,
    String assetPrefix = defaultPrefix,
    int maxCachedChunks = 32,
  }) async => CommentsAssets(
    await readManifest(assetPrefix: assetPrefix),
    self: self,
    assetPrefix: assetPrefix,
    maxCachedChunks: maxCachedChunks,
  );

  /// Reads the comments' manifest.
  static Future<CommentsManifest> readManifest({
    String assetPrefix = defaultPrefix,
  }) async => CommentsManifest.fromJson(
    _$json.decode(await _load('$assetPrefix/manifest.json')),
  );

  /// Where the app bundles them.
  static const String defaultPrefix = 'assets/comments';

  /// Parsed manifest describing chunk layout and metadata.
  final CommentsManifest manifest;

  // Each author's user id, by the name the files have.
  final Map<String, UserId> _ids;

  /// The discussion's authors, as [manifest] lists them.
  late final List<SeedPerson> senders = [
    for (final MapEntry(key: name, value: id) in _ids.entries)
      SeedPerson(id, name),
  ];

  /// Root folder for manifest and chunk JSON.
  final String assetPrefix;

  /// Upper bound on retained parsed chunks. Excess entries are evicted in
  /// least-recently-used order so the cache cannot grow unbounded.
  final int maxCachedChunks;

  /// LRU cache of parsed asset chunks (insertion order = access order).
  final LinkedHashMap<int, List<IChatMessage>> _$chunks =
      LinkedHashMap<int, List<IChatMessage>>();

  /// On native: loads from bundled assets via rootBundle.
  /// On web: fetches on demand via HTTP (assets excluded from service worker).
  static Future<Uint8List> _load(String assetPath) =>
      environment_specific.$loadAssetBytes(assetPath);

  // A file's bytes to its object, with no text of ~90 KB made on the way.
  static final Codec<Object?, List<int>> _$json = json.fuse(utf8);

  /// The comments of `[fromId, toId]`, ascending; [inPlace] parses a file not
  /// parsed yet on this isolate.
  ///
  /// Off the UI thread otherwise: detecting and parsing a chunk's bodies took
  /// longer than a frame, in the middle of the scroll that reached the chunk.
  /// An open's window is parsed in place: no scroll runs yet, and the chat
  /// waits on it, so a spawn would only add to that wait.
  Future<List<IChatMessage>> read(
    int fromId,
    int toId, {
    bool inPlace = false,
  }) async {
    final last = manifest.totalMessages - 1;
    final from = fromId < 0 ? 0 : fromId;
    final to = toId > last ? last : toId;
    if (to < from) return const [];
    return [
      for (
        var chunk = from ~/ manifest.chunkSize;
        chunk <= to ~/ manifest.chunkSize;
        chunk++
      )
        for (final message in await _chunk(chunk, inPlace: inPlace))
          if (message.id >= from && message.id <= to) message,
    ];
  }

  Future<List<IChatMessage>> _chunk(int index, {required bool inPlace}) async {
    // Cache hit: re-promote to most-recently-used.
    if (_$chunks.remove(index) case final cached?) {
      return _$chunks[index] = cached;
    }
    if (index >= manifest.chunks.length) return const [];
    final bytes = await _load('$assetPrefix/${manifest.chunks[index]}');
    final chunk = (bytes, _ids, DateTime.now());
    final messages = inPlace
        ? _parse(chunk)
        : await compute(_parse, chunk, debugLabel: 'comments chunk $index');
    _$chunks[index] = messages;
    while (_$chunks.length > maxCachedChunks) {
      _$chunks.remove(_$chunks.keys.first);
    }
    return messages;
  }

  // The messages of a chunk file, bodies detected and parsed; a message with
  // no time takes the base time.
  static List<IChatMessage> _parse(
    (Uint8List, Map<String, UserId>, DateTime) chunk,
  ) {
    final (bytes, ids, baseTime) = chunk;
    return switch (_$json.decode(bytes)) {
      final List<Object?> items => <IChatMessage>[
        for (final item in items) _message(item, ids, baseTime),
      ],
      _ => throw const FormatException('A comments file is not a list'),
    };
  }

  static ChatMessage$User _message(
    Object? json,
    Map<String, UserId> ids,
    DateTime baseTime,
  ) {
    if (json case {'id': final int id, 'sender': final String sender}) {
      final createdAt = switch (json['createdAt']) {
        final String time => DateTime.tryParse(time) ?? baseTime,
        _ => baseTime,
      };
      return ChatMessage$User(
        id: id,
        sender: sender,
        senderId: ids[sender],
        createdAt: createdAt,
        updatedAt: createdAt,
        // Receive fallback — once, when the message model is made.
        content: ChatBodyMarkdown.received(switch (json['content']) {
          final String content => content,
          _ => '',
        }),
      );
    }
    throw const FormatException('A comment needs an "id" and a "sender"');
  }
}
