import 'package:content_model/src/collection/collection_contents.dart';
import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/sync/chat_filter.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/sync_commit.dart';
import 'package:content_model/src/sync/sync_engine.dart';
import 'package:content_model/src/sync/sync_source.dart';
import 'package:content_model/src/sync/sync_store.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:listen/listen.dart';

/// The user's chat list, headless: every chat's summary in
/// [ChatSummary.order], from the device's account cache first and kept
/// current by the [SyncEngine].
///
/// ## Where the summaries come from
///
/// | Source | When | A chat already listed |
/// | --- | --- | --- |
/// | the store ([load]) | at once, before any network | kept (a commit heard meanwhile is newer) |
/// | the engine's commits | after each write it commits: patched per update ([ChatListPatch]), fetched by id, reloaded after too long | replaced |
/// | the server's pages ([loadMore]) | when the host asks for more | kept (the log keeps it current; the page's copy may be older) |
///
/// A chat an update names that the list does not have is fetched by the
/// engine and arrives in a commit, in its place by order.
///
/// ## Folders and filters
///
/// [value] is every chat; [folder] is the view of one folder (the main
/// list, the archive, a folder of the user's own), each notifying only when
/// its own chats change. [filters] is the user's chat filters, read with
/// the list and kept by the engine's commits; a filter's chats are
/// [ChatFilter.select] of [value].
///
/// Notifies once per change of [value]. After [dispose] it is silent and
/// stops following the engine.
final class ChatList
    with ChangeNotifier
    implements ValueListenable<List<ChatSummary>> {
  /// The chat list of [store], kept by [engine], paged from [source]
  /// [pageSize] chats at a time.
  ChatList({
    required SyncEngine engine,
    required SyncStore store,
    required SyncSource source,
    this.pageSize = 100,
  }) : _engine = engine,
       _store = store,
       _source = source {
    if (pageSize < 1) {
      throw ArgumentError.value(pageSize, 'pageSize', 'is below 1');
    }
    _$stopFollowing = engine.followCommits(_heard);
  }

  final SyncEngine _engine;
  final SyncStore _store;
  final SyncSource _source;

  /// How many chats one [loadMore] page asks for.
  final int pageSize;

  final Map<CachedChatId, ChatSummary> _$chats = {};
  List<ChatSummary> _$value = const [];
  final Map<ChatFolder, _ChatListFolder> _$folders = {};
  final _ChatListFilters _$filters = _ChatListFilters();
  late final void Function() _$stopFollowing;
  Future<void>? _$loading;
  Future<int>? _$paging;
  PageToken? _$next;
  bool _$exhausted = false;
  bool _$disposed = false;
  bool _$filtersHeard = false;

  @override
  List<ChatSummary> get value => _$value;

  /// Whether the server may have chats past the pages read so far.
  bool get hasMore => !_$exhausted;

  /// The chats of [folder], in order.
  ValueListenable<List<ChatSummary>> folder(ChatFolder folder) => _$folders
      .putIfAbsent(folder, () => _ChatListFolder(folder, _inFolder(folder)));

  /// The user's chat filters, in order; notifies when they change.
  ValueListenable<ChatFilters> get filters => _$filters;

  /// Reads the chat list kept on the device. Once; a second call answers
  /// the first's future.
  Future<void> load() => _$loading ??= _load();

  Future<void> _load() async {
    final cached = await _store.readChats();
    final filters = await _store.readFilters();
    if (_$disposed) return;
    for (final summary in cached) {
      _$chats.putIfAbsent(summary.chat, () => summary);
    }
    // A commit heard meanwhile is newer than the stored filters.
    if (!_$filtersHeard) _$filters.update(filters);
    _changed();
  }

  /// Reads the server's chat list a page after the last one read, until a
  /// page brings a chat the list does not have or the list ends, and
  /// answers how many chats it added. One at a time: a call while one runs
  /// answers the running one's future.
  ///
  /// The added chats are handed to the engine to store. Fails as the
  /// source's [SyncSource.chats] fails.
  Future<int> loadMore() =>
      _$paging ??= _loadMore().whenComplete(() => _$paging = null);

  Future<int> _loadMore() async {
    var added = 0;
    while (added == 0 && !_$exhausted && !_$disposed) {
      final page = await _source.chats(limit: pageSize, after: _$next);
      if (_$disposed) break;
      _$next = page.next;
      _$exhausted = page.next == null;
      final fresh = [
        for (final summary in page.chats)
          if (!_$chats.containsKey(summary.chat)) summary,
      ];
      for (final summary in fresh) {
        _$chats[summary.chat] = summary;
      }
      added += fresh.length;
      _changed();
      if (fresh.isNotEmpty) await _engine.addChats(fresh);
    }
    return added;
  }

  void _heard(SyncCommit commit) {
    if (_$disposed) return;
    commit.removedChats.forEach(_$chats.remove);
    for (final summary in commit.chats) {
      _$chats[summary.chat] = summary;
    }
    if (commit.filters case final filters?) {
      _$filtersHeard = true;
      _$filters.update(filters);
    }
    _changed();
  }

  void _changed() {
    final sorted = [..._$chats.values]..sort(ChatSummary.compare);
    final next = List<ChatSummary>.unmodifiable(sorted);
    if (ValueEquality.lists(next, _$value)) return;
    _$value = next;
    for (final view in _$folders.values) {
      view.update(_inFolder(view.folder));
    }
    notifyListeners();
  }

  List<ChatSummary> _inFolder(ChatFolder folder) => List.unmodifiable([
    for (final summary in _$value)
      if (summary.folder == folder) summary,
  ]);

  /// Stops following the engine and disposes the folder views. Idempotent.
  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$stopFollowing();
    for (final view in _$folders.values) {
      view.dispose();
    }
    _$folders.clear();
    _$filters.dispose();
    super.dispose();
  }
}

// One folder's chats, notifying only when they change.
final class _ChatListFolder
    with ChangeNotifier
    implements ValueListenable<List<ChatSummary>> {
  _ChatListFolder(this.folder, this._$value);

  final ChatFolder folder;
  List<ChatSummary> _$value;

  @override
  List<ChatSummary> get value => _$value;

  void update(List<ChatSummary> next) {
    if (ValueEquality.lists(next, _$value)) return;
    _$value = next;
    notifyListeners();
  }
}

// The user's chat filters, notifying only when they change.
final class _ChatListFilters
    with ChangeNotifier
    implements ValueListenable<ChatFilters> {
  ChatFilters _$value = ChatFilters.empty;

  @override
  ChatFilters get value => _$value;

  void update(ChatFilters next) {
    if (next == _$value) return;
    _$value = next;
    notifyListeners();
  }
}
