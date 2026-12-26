import 'package:content_model/content_model.dart';
import 'package:l/l.dart';
import 'package:listen/listen.dart';
import 'package:meta/meta.dart';

/// One page a server answered: its [items], and where the next page starts.
@immutable
final class LibraryPage<T> {
  /// A page of [items]; [next] is the cursor of the page after it.
  const LibraryPage(this.items, {this.next});

  /// The items, in the server's order.
  final List<T> items;

  /// What asks for the page after this one; null when this is the last.
  final PageToken? next;
}

/// A pack as a list of packs names it: which one, and its title. What it
/// holds is asked for on its own.
typedef PackHeader = ({PackId id, String title});

/// Asks a server for one page, the first where [after] is null; fails when it
/// was not answered.
typedef PageRequest<T> = Future<LibraryPage<T>> Function(PageToken? after);

/// The packs the server has the account with, as collections: the list, read
/// page by page, and each pack's contents, read page by page as they are
/// wanted.
///
/// The seam says how a collection's contents load and nothing of how the list
/// does: [loadPacks] is that one thing beside it.
abstract interface class AccountPackList implements CollectionSource {
  /// Reads the next page of the list into [collections], each pack idle;
  /// whether there is another after it. Once all are read it asks nothing and
  /// answers false.
  ///
  /// Fails as the request did, with the list as it was: asked again, it
  /// reads the same page.
  Future<bool> loadPacks();
}

/// An [AccountPackList] over a server's two requests.
final class AccountPackList$Requested implements AccountPackList {
  /// The packs [list] answers, the contents of each [contents].
  AccountPackList$Requested({
    required PageRequest<PackHeader> list,
    required PageRequest<ContentDescriptor> Function(PackId id) contents,
  }) : _list = list,
       _contents = contents;

  final PageRequest<PackHeader> _list;
  final PageRequest<ContentDescriptor> Function(PackId id) _contents;

  final ValueNotifier<List<Collection>> _$collections = ValueNotifier(const []);
  Future<bool>? _$listing;
  PageToken? _$next;
  bool _$listed = false;
  final Set<CollectionId> _$paging = {};
  bool _$disposed = false;

  @override
  ValueListenable<List<Collection>> get collections => _$collections;

  @override
  Future<bool> loadPacks() =>
      _$listing ??= _loadPacks().whenComplete(() => _$listing = null);

  Future<bool> _loadPacks() async {
    if (_$listed || _$disposed) return false;
    final page = await _list(_$next);
    if (_$disposed) return false;
    _$next = page.next;
    _$listed = page.next == null;
    final known = {for (final listed in _$collections.value) listed.id};
    final fresh = [
      for (final (:id, :title) in page.items)
        if (known.add(CollectionId.set(id.value)))
          Collection(
            id: CollectionId.set(id.value),
            metadata: CollectionMetadata(
              title: title,
              flags: CollectionFlags.installed,
            ),
            contents: CollectionContents.idle,
          ),
    ];
    if (fresh.isNotEmpty) {
      _$collections.value = List.unmodifiable([
        ..._$collections.value,
        ...fresh,
      ]);
    }
    return !_$listed;
  }

  @override
  Future<void> load(CollectionId id) async {
    if (_$disposed) return;
    switch (_contentsOf(id)) {
      case CollectionContents$Idle() || CollectionContents$Failed():
        break;
      case CollectionContents$Loading() || CollectionContents$Loaded() || null:
        return;
    }
    _publish(id, CollectionContents.loading);
    final contents = await _Pages.first(_contents(_packOf(id)));
    _publish(id, contents);
  }

  @override
  Future<void> loadMore(CollectionId id) async {
    if (_$disposed) return;
    if (_contentsOf(id) case final CollectionContents$Loaded loaded
        when loaded.nextPageToken != null && _$paging.add(id)) {
      final more = await _Pages.after(loaded, _contents(_packOf(id)));
      _$paging.remove(id);
      if (more != null) _publish(id, more);
    }
  }

  static PackId _packOf(CollectionId id) => switch (id) {
    CollectionId$Set(:final id) => PackId(id),
    _ => throw ArgumentError.value(id, 'id', 'No pack is listed as'),
  };

  CollectionContents? _contentsOf(CollectionId id) {
    for (final listed in _$collections.value) {
      if (listed.id == id) return listed.contents;
    }
    return null;
  }

  void _publish(CollectionId id, CollectionContents contents) {
    if (_$disposed) return;
    _$collections.value = List.unmodifiable([
      for (final listed in _$collections.value)
        if (listed.id == id)
          Collection(id: id, metadata: listed.metadata, contents: contents)
        else
          listed,
    ]);
  }

  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$collections.dispose();
  }
}

/// A [SearchSource] over a server's request, one query at a time.
final class SearchSource$Requested implements SearchSource {
  /// The results [_find] answers for a query.
  SearchSource$Requested(this._find);

  final PageRequest<ContentDescriptor> Function(String query) _find;

  final ValueNotifier<Collection> _$results = ValueNotifier(
    _resultsOf('', CollectionContents.idle),
  );
  // Counts the queries: an answer of an older one is dropped.
  int _$query = 0;
  bool _$paging = false;
  bool _$disposed = false;

  @override
  ValueListenable<Collection> get results => _$results;

  static Collection _resultsOf(String query, CollectionContents contents) =>
      Collection(id: CollectionId.query(query), contents: contents);

  @override
  Future<void> search(String query) async {
    if (_$disposed || _$results.value.id == CollectionId.query(query)) return;
    final mine = ++_$query;
    _$paging = false;
    if (query.trim().isEmpty) {
      _$results.value = _resultsOf(query, CollectionContents.idle);
      return;
    }
    _$results.value = _resultsOf(query, CollectionContents.loading);
    final contents = await _Pages.first(_find(query));
    if (_$disposed || mine != _$query) return;
    _$results.value = _resultsOf(query, contents);
  }

  @override
  Future<void> loadMore() async {
    if (_$disposed || _$paging) return;
    if (_$results.value case Collection(
      :final CollectionId$Query id,
      contents: final CollectionContents$Loaded loaded,
    ) when loaded.nextPageToken != null) {
      final mine = _$query;
      _$paging = true;
      final more = await _Pages.after(loaded, _find(id.text));
      if (_$disposed || mine != _$query) return;
      _$paging = false;
      if (more != null) _$results.value = _resultsOf(id.text, more);
    }
  }

  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$results.dispose();
  }
}

/// The contents a page request comes to.
abstract final class _Pages {
  /// The first page: loaded, or failed with what the request failed with.
  static Future<CollectionContents> first(
    PageRequest<ContentDescriptor> request,
  ) async {
    try {
      final page = await request(null);
      return _loaded(page.items, page.next);
    } on Object catch (error, stackTrace) {
      return CollectionContents.failed(error, stackTrace);
    }
  }

  /// [loaded] with its next page; null when that one failed, and the contents
  /// stay as they were for it to be asked again.
  static Future<CollectionContents?> after(
    CollectionContents$Loaded loaded,
    PageRequest<ContentDescriptor> request,
  ) async {
    try {
      final page = await request(loaded.nextPageToken);
      final held = {for (final item in loaded.items) item.key};
      return CollectionContents.loaded([
        ...loaded.items,
        for (final item in page.items)
          if (held.add(item.key)) CollectionItem.described(item),
      ], nextPageToken: page.next);
    } on Object catch (error, stackTrace) {
      l.w('The next page was not read: $error', stackTrace);
      return null;
    }
  }

  static CollectionContents _loaded(
    List<ContentDescriptor> items,
    PageToken? next,
  ) => CollectionContents.loaded([
    for (final item in items) CollectionItem.described(item),
  ], nextPageToken: next);
}
