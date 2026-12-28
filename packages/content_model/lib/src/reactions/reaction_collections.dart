import 'dart:async';

import 'package:content_model/src/collection/collection.dart';
import 'package:content_model/src/collection/collection_contents.dart';
import 'package:content_model/src/collection/collection_id.dart';
import 'package:content_model/src/data/collection_source.dart';
import 'package:content_model/src/reactions/reaction.dart';
import 'package:listen/listen.dart';

/// What the full picker of reactions browses: the reactions in the strip's
/// order, then the host's packs of custom emoji.
///
/// The first [firstCount] are [first], in the places the strip's own take; the
/// rest are [recent] when a custom emoji is among them and [popular] when not.
/// A chat with a list of its own has only that list, as one [first].
///
/// The reactions are fixed for the life of the source. It loads the packs
/// through the host's source and disposes nothing of it.
final class ReactionCollections implements CollectionSource {
  /// [reactions] in the strip's order, then the collections of [packs].
  ReactionCollections({
    required List<Reaction> reactions,
    CollectionSource? packs,
  }) : this._(_sections(reactions), packs);

  /// [reactions] as one grid: the list of a chat that has one.
  ReactionCollections.flat({required List<Reaction> reactions})
    : this._([_loaded(first, reactions)], null);

  ReactionCollections._(this._own, this._packs) {
    _packs?.collections.addListener(_onPacks);
  }

  /// How many reactions [first] holds beside a rest.
  static const int firstCount = 16;

  /// The first reactions, which have no title.
  static const CollectionId first = CollectionId.category('reactions');

  /// The rest, with custom emoji the user picked lately.
  static const CollectionId recent = CollectionId.category('reactions-recent');

  /// The rest of the set.
  static const CollectionId popular = CollectionId.category(
    'reactions-popular',
  );

  final List<Collection> _own;
  final CollectionSource? _packs;
  late final ValueNotifier<List<Collection>> _collections = ValueNotifier(
    _joined(),
  );
  var _disposed = false;

  @override
  ValueListenable<List<Collection>> get collections => _collections;

  @override
  Future<void> load(CollectionId id) async => _packs?.load(id);

  @override
  Future<void> loadMore(CollectionId id) async => _packs?.loadMore(id);

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _packs?.collections.removeListener(_onPacks);
    _collections.dispose();
  }

  void _onPacks() => _collections.value = _joined();

  List<Collection> _joined() =>
      List.unmodifiable([..._own, ...?_packs?.collections.value]);

  static List<Collection> _sections(List<Reaction> reactions) {
    final rest = reactions.skip(firstCount).toList();
    return [
      _loaded(first, reactions.take(firstCount)),
      if (rest.isNotEmpty)
        _loaded(
          rest.any(
                (reaction) => switch (reaction) {
                  Reaction$Custom() => true,
                  Reaction$Emoji() => false,
                },
              )
              ? recent
              : popular,
          rest,
        ),
    ];
  }

  static Collection _loaded(CollectionId id, Iterable<Reaction> reactions) =>
      Collection(
        id: id,
        contents: CollectionContents.loaded([
          for (final reaction in reactions) CollectionItem.bare(reaction.key),
        ]),
      );
}
