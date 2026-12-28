import 'package:content_model/content_model.dart';

/// An in-memory [ContentOpenedReport] for tests: keeps what it is told, and
/// delivers it at once while [online], else when it is set online again.
final class FakeContentOpenedReport implements ContentOpenedReport {
  /// Every call that was kept, oldest first.
  final List<(CachedChatId, Set<int>)> calls = [];

  /// The ids the server got, per chat.
  final Map<CachedChatId, Set<int>> delivered = {};

  /// When non-null, every call fails with it and keeps nothing.
  Exception? failure;

  final Map<CachedChatId, Set<int>> _$waiting = {};
  bool _$online = true;

  /// Whether the server can be reached.
  bool get online => _$online;

  set online(bool value) {
    _$online = value;
    _deliver();
  }

  @override
  Future<void> opened(CachedChatId chat, Set<int> messages) async {
    if (failure case final failure?) throw failure;
    calls.add((chat, Set.unmodifiable(messages)));
    (_$waiting[chat] ??= {}).addAll(messages);
    _deliver();
  }

  void _deliver() {
    if (!_$online) return;
    for (final MapEntry(key: chat, value: ids) in _$waiting.entries) {
      (delivered[chat] ??= {}).addAll(ids);
    }
    _$waiting.clear();
  }
}
