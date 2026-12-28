import 'package:chat_scroll_view_example/src/feature/packs/data/account_packs.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:listen/listen.dart' as listen;

/// Where the server's list of the account's packs stands, and what asks for
/// it again.
typedef PackListing = ({
  ValueListenable<AccountPacksState> state,
  Future<void> Function() load,
});

/// The packs of one [PackKind] the user installed, in the content library's
/// order, as the collections a panel page lists: the stickers page's packs,
/// the emoji page's packs of custom emoji.
///
/// The library says which packs and in what order
/// (`ContentLibrary.installedPacks`); the [PackSource] says what each holds.
/// A pack still being looked up is listed loading (the page shows its
/// skeleton), one that was not answered failed (its load asks again), a pack
/// the source cannot find is left out, and a pack added or removed in a pack
/// sheet comes and goes at once: a page lists what the user has, not every
/// pack the host knows.
///
/// With no pack installed yet, one collection stands in for the server's
/// list while it loads or once it failed, its load asking for the list again.
///
/// It owns nothing: [dispose] only stops listening.
final class InstalledPacksSource implements CollectionSource {
  /// The installed packs of `kind` in [library], resolved through [packs].
  InstalledPacksSource({
    required PackKind kind,
    required ContentLibrary library,
    required PackSource packs,
    PackListing? listing,
  }) : _installed = library.installedPacks(kind),
       _packs = packs,
       _listing = listing {
    _collections = listen.ValueNotifier(_collect());
    _installed.addListener(_republish);
    _packs.changes.addListener(_republish);
    _listing?.state.addListener(_republish);
    _lookUpNew();
  }

  final listen.ValueListenable<List<PackId>> _installed;
  final PackSource _packs;
  final PackListing? _listing;
  late final listen.ValueNotifier<List<Collection>> _collections;
  var _disposed = false;

  @override
  listen.ValueListenable<List<Collection>> get collections => _collections;

  // The page asks as a pack comes near; a pack is looked up once listed
  // anyway, so this only retries one that failed.
  @override
  Future<void> load(CollectionId id) async {
    switch (id) {
      case CollectionId$Set(:final id):
        await _packs.lookup(PackId(id));
      case _standInId:
        await _listing?.load();
      default:
        break;
    }
  }

  // A pack is one page.
  @override
  Future<void> loadMore(CollectionId id) async {}

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _installed.removeListener(_republish);
    _packs.changes.removeListener(_republish);
    _listing?.state.removeListener(_republish);
    _collections.dispose();
  }

  void _republish() {
    if (_disposed) return;
    _collections.value = _collect();
    _lookUpNew();
  }

  // Each listed pack nobody asked for yet; the answer arrives through the
  // source's changes, which publish again.
  void _lookUpNew() {
    for (final id in _installed.value) {
      if (_packs.peek(id) case PackLookup$Idle()) _packs.lookup(id).ignore();
    }
  }

  static const CollectionId _standInId = CollectionId.category('installed');

  List<Collection> _collect() => List.unmodifiable(
    [
      if (_installed.value.isEmpty)
        switch (_listing?.state.value) {
          AccountPacksState$Loading() => _standIn(CollectionContents.loading),
          AccountPacksState$Failed(:final error) => _standIn(
            CollectionContents.failed(error),
          ),
          AccountPacksState$Loaded() || null => null,
        },
      for (final id in _installed.value)
        switch (_packs.peek(id)) {
          PackLookup$Found(:final pack) => _installedCollection(pack),
          PackLookup$Idle() ||
          PackLookup$Loading() => _unanswered(id, CollectionContents.loading),
          PackLookup$Failed(:final error, :final stackTrace) => _unanswered(
            id,
            CollectionContents.failed(error, stackTrace),
          ),
          PackLookup$NotFound() => null,
        },
    ].nonNulls,
  );

  static Collection _standIn(CollectionContents contents) =>
      Collection(id: _standInId, contents: contents);

  static Collection _unanswered(PackId id, CollectionContents contents) =>
      Collection(
        id: CollectionId.set(id.value),
        metadata: const CollectionMetadata(flags: CollectionFlags.installed),
        contents: contents,
      );

  static Collection _installedCollection(Pack pack) {
    final collection = pack.collection;
    return Collection(
      id: collection.id,
      metadata: CollectionMetadata(
        title: pack.title,
        cover: pack.cover,
        flags: pack.official
            ? CollectionFlags.installed | CollectionFlags.official
            : CollectionFlags.installed,
      ),
      contents: collection.contents,
    );
  }
}
