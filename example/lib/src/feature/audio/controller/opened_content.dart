import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// The messages whose voice or round video was opened in this run: a row
/// takes its mark off by it.
///
/// It stands where the server's word would: [opened] keeps what a server is
/// to be told, for the platforms that show nothing before its answer too.
final class OpenedContent extends ChangeNotifier
    implements ContentOpenedReport {
  final Map<CachedChatId, Set<int>> _$opened = {};

  /// Whether the message [id] of [chat] was opened.
  bool has(CachedChatId chat, int id) => _$opened[chat]?.contains(id) ?? false;

  /// The messages [ids] of [chat] are opened.
  void add(CachedChatId chat, Set<int> ids) {
    final had = _$opened[chat] ??= {};
    if (had.containsAll(ids)) return;
    had.addAll(ids);
    notifyListeners();
  }

  @override
  Future<void> opened(CachedChatId chat, Set<int> messages) async =>
      add(chat, messages);
}
