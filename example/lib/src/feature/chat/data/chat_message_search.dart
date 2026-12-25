import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_ui/chat_ui.dart' show ChatMessageArchive;

/// The search in one chat's messages.
abstract final class ChatMessageSearch {
  /// Scans the full known id range — not only the viewport cache.
  ///
  /// Reads the chat's [ChatMessageArchive]: the source itself when it holds
  /// its history, else its range fetch in full chunks. Yields between batches
  /// so a newer submit can supersede the scan ([isCancelled]).
  static Future<List<int>> allIds(
    ChatDataSource dataSource,
    String rawQuery, {
    required bool Function() isCancelled,
  }) async {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return const [];

    final archive = ChatMessageArchive.of(dataSource);
    final oldest = archive.oldestKnownId;
    final newest = archive.newestKnownId;
    if (oldest == null || newest == null || oldest > newest) return const [];

    const batch = 256;
    final hits = <int>[];
    for (var from = oldest; from <= newest; from += batch) {
      if (isCancelled()) return hits;
      final messages = await archive.messagesBetween(
        from,
        math.min(newest, from + batch - 1),
      );
      if (isCancelled()) return hits;
      for (final message in messages) {
        if (_matches(message, query)) hits.add(message.id);
      }
      await Future<void>.delayed(Duration.zero);
    }
    return hits;
  }

  // Whether the body of [message] contains [query] (already lower-cased).
  static bool _matches(IChatMessage message, String query) {
    final text = message.text;
    if (text == null) return false;
    return text.toLowerCase().contains(query);
  }
}
