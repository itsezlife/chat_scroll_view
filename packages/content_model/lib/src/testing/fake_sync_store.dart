import 'package:content_model/content_model.dart';
import 'package:content_model/src/testing/fake_gate.dart';
import 'package:content_model/src/testing/fake_message_cache.dart';

/// An in-memory [SyncStore] for tests over a [FakeMessageCache], with a
/// switch that makes it fail, a [gate] that holds its writes, and the
/// applications it committed.
///
/// Honours the whole seam contract. Set [failure] to simulate unreachable
/// storage: every call then fails with it and changes nothing (set the
/// message cache's own `failure` only to fail the cache's direct calls; an
/// [apply] through it would then stop part way, which a real store's
/// transaction never does).
final class FakeSyncStore implements SyncStore {
  /// An empty store over [messages], a new [FakeMessageCache] by default.
  FakeSyncStore({FakeMessageCache? messages})
    : messages = messages ?? FakeMessageCache();

  @override
  final FakeMessageCache messages;

  /// Holds [apply], [markOpened] and [reset] until released, so a test can race them.
  final FakeGate gate = FakeGate();

  /// When non-null, every call fails with this exception and changes
  /// nothing.
  Exception? failure;

  /// Every application committed, oldest first.
  final List<SyncApplication> applied = [];

  /// How many [reset]s succeeded.
  int resetCount = 0;

  SyncState? _$state;
  final Map<CachedChatId, ChatSummary> _$chats = {};
  ChatFilters _$filters = ChatFilters.empty;

  @override
  Future<SyncState?> readState() async {
    _fail();
    return _$state;
  }

  @override
  Future<List<ChatSummary>> readChats() async {
    _fail();
    return [..._$chats.values]..sort(ChatSummary.compare);
  }

  @override
  Future<ChatFilters> readFilters() async {
    _fail();
    return _$filters;
  }

  @override
  Future<void> apply(SyncApplication application) async {
    await gate.turn();
    _fail();
    for (final MapEntry(key: chat, value: rows) in application.puts.entries) {
      await messages.put(chat, rows);
    }
    for (final MapEntry(key: chat, value: ids) in application.deletes.entries) {
      await messages.delete(chat, ids);
    }
    for (final MapEntry(key: chat, value: pictures)
        in application.reactions.entries) {
      for (final MapEntry(key: id, value: reactions) in pictures.entries) {
        final span = await messages.read(chat, id, id);
        await messages.put(chat, [
          for (final row in span.messages) row.withReactions(reactions),
        ]);
      }
    }
    for (final MapEntry(key: chat, value: times)
        in application.opened.entries) {
      for (final MapEntry(key: id, value: at) in times.entries) {
        await _markOpened(chat, {id}, at);
      }
    }
    for (final chat in application.removedChats) {
      _$chats.remove(chat);
      await messages.clearChat(chat);
    }
    for (final summary in application.chats) {
      _$chats[summary.chat] = summary;
    }
    if (application.filters case final filters?) _$filters = filters;
    _$state = application.state;
    applied.add(application);
  }

  @override
  Future<void> markOpened(
    CachedChatId chat,
    Set<int> ids, {
    DateTime? at,
  }) async {
    await gate.turn();
    _fail();
    await _markOpened(chat, ids, at);
  }

  Future<void> _markOpened(
    CachedChatId chat,
    Set<int> ids,
    DateTime? at,
  ) async {
    for (final id in ids) {
      final span = await messages.read(chat, id, id);
      await messages.put(chat, [
        for (final row in span.messages) row.withContentOpened(at: at),
      ]);
    }
  }

  @override
  Future<void> reset() async {
    await gate.turn();
    _fail();
    _$state = null;
    _$chats.clear();
    _$filters = ChatFilters.empty;
    await messages.clear();
    resetCount++;
  }

  void _fail() {
    if (failure case final failure?) throw failure;
  }
}
