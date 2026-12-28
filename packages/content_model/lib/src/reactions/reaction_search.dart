import 'dart:async';

import 'package:content_model/src/collection/collection.dart';
import 'package:content_model/src/collection/collection_contents.dart';
import 'package:content_model/src/collection/collection_id.dart';
import 'package:content_model/src/data/collection_source.dart';
import 'package:content_model/src/data/search_source.dart';
import 'package:content_model/src/identity/content_descriptor.dart';
import 'package:content_model/src/identity/content_key.dart';
import 'package:content_model/src/reactions/reaction.dart';
import 'package:listen/listen.dart';

/// A host's search of emoji narrowed to what can be a reaction: an emoji of
/// the set, in whatever tone or form it is found, and any custom emoji. With
/// packs, their loaded custom emoji that stand for a found emoji or are named
/// by the query follow.
///
/// A page with fewer than [enough] of them is read on from by itself, so
/// results that are all left out do not look like none.
///
/// It drives the source it is given and disposes nothing of it: a search other
/// surfaces share answers one of them at a time, so give it one of its own.
final class ReactionSearch implements SearchSource {
  /// The reactions among what a search source finds.
  ReactionSearch(
    this._all, {
    required Iterable<Reaction> set,
    CollectionSource? packs,
  }) : _packs = packs,
       _set = {
         for (final reaction in set)
           if (reaction case Reaction$Emoji(:final emoji))
             _plain(emoji): reaction,
       } {
    _all.results.addListener(_onResults);
  }

  /// How many results are enough for the first page.
  static const int enough = 24;

  final SearchSource _all;
  final CollectionSource? _packs;
  final Map<String, Reaction> _set;
  late final ValueNotifier<Collection> _results = ValueNotifier(
    _narrowed(_all.results.value),
  );
  var _disposed = false;

  @override
  ValueListenable<Collection> get results => _results;

  @override
  Future<void> search(String query) => _all.search(query);

  @override
  Future<void> loadMore() => _all.loadMore();

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _all.results.removeListener(_onResults);
    _results.dispose();
  }

  void _onResults() {
    final narrowed = _narrowed(_all.results.value);
    if (narrowed.contents case CollectionContents$Loaded(
      :final items,
      nextPageToken: != null,
    ) when items.length < enough) {
      // The source is still telling of this page.
      scheduleMicrotask(() {
        if (!_disposed) unawaited(_all.loadMore());
      });
    }
    _results.value = narrowed;
  }

  Collection _narrowed(Collection all) => switch (all.contents) {
    CollectionContents$Loaded(:final items, :final nextPageToken) => Collection(
      id: all.id,
      metadata: all.metadata,
      contents: CollectionContents.loaded(
        {
          for (final item in items) ?_itemOf(item),
          ..._inPacks(all.id, items),
        }.toList(),
        nextPageToken: nextPageToken,
      ),
    ),
    _ => all,
  };

  Iterable<CollectionItem> _inPacks(
    CollectionId query,
    List<CollectionItem> found,
  ) {
    final packs = _packs;
    if (packs == null) return const [];
    final emoji = {
      for (final item in found)
        if (item.key case ContentKey$Unicode(:final sequence)) _plain(sequence),
    };
    final text = switch (query) {
      CollectionId$Query(:final text) => text.trim().toLowerCase(),
      _ => '',
    };
    bool matches(ContentDescriptor of) =>
        switch (of.emoji) {
          final stands? => emoji.contains(_plain(stands)),
          null => false,
        } ||
        (text.isNotEmpty &&
            (of.spokenName?.toLowerCase().contains(text) ?? false));
    return [
      for (final Collection(:contents) in packs.collections.value)
        if (contents case CollectionContents$Loaded(:final items))
          for (final item in items)
            if (item.descriptor case final of? when matches(of)) item,
    ];
  }

  CollectionItem? _itemOf(CollectionItem item) => switch (item.key) {
    ContentKey$Unicode(:final sequence) => switch (_set[_plain(sequence)]) {
      final reaction? when reaction.key == item.key => item,
      final reaction? => CollectionItem.bare(reaction.key),
      null => null,
    },
    ContentKey$Document() || ContentKey$External() => item,
  };

  // An emoji without its skin tones and variation selectors.
  static String _plain(String emoji) => String.fromCharCodes([
    for (final rune in emoji.runes)
      if (rune != 0xFE0F && (rune < 0x1F3FB || rune > 0x1F3FF)) rune,
  ]);
}
