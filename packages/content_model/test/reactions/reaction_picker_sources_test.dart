/// What the full picker of reactions browses and searches.
///
/// **Seam:** [ReactionCollections] and [ReactionSearch] over the host's own
/// sources (their fakes).
library;

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

import 'support.dart';

final _set = [for (var i = 0; i < 20; i++) Reaction.emoji('e$i')];

List<Reaction> _of(Collection collection) => switch (collection.contents) {
  CollectionContents$Loaded(:final items) => [
    for (final item in items) Reaction.ofKey(item.key),
  ],
  _ => const [],
};

void main() {
  group('the collections', () {
    test('are the first sixteen, the popular rest, then the packs', () async {
      final packs = FakeCollectionSource([
        FakeCollectionSpec(
          const CollectionId.set('cats'),
          pages: FakePages([
            [CollectionItem.bare(cat.key)],
          ]),
        ),
      ]);
      final source = ReactionCollections(reactions: _set, packs: packs);
      addTearDown(packs.dispose);
      addTearDown(source.dispose);

      expect(source.collections.value.map((c) => c.id), const [
        ReactionCollections.first,
        ReactionCollections.popular,
        CollectionId.set('cats'),
      ]);
      expect(_of(source.collections.value.first), _set.take(16));
      expect(_of(source.collections.value[1]), _set.skip(16));

      await source.load(const CollectionId.set('cats'));
      expect(_of(source.collections.value.last), [cat]);
    });

    test('call the rest recently used when a custom one is among it', () {
      final source = ReactionCollections(reactions: [..._set, cat]);
      addTearDown(source.dispose);
      expect(source.collections.value.last.id, ReactionCollections.recent);
    });

    test('are one grid for a list of the chat, without the packs', () {
      final packs = FakeCollectionSource(const [
        FakeCollectionSpec(CollectionId.set('cats')),
      ]);
      final source = ReactionCollections.flat(reactions: _set);
      addTearDown(packs.dispose);
      addTearDown(source.dispose);
      expect(_of(source.collections.value.single), _set);
    });
  });

  group('a search', () {
    Future<List<Reaction>> found(
      List<List<ContentKey>> pages, {
      List<Reaction> set = const [like, heart],
    }) async {
      final all = FakeSearchSource({
        'q': FakePages([
          for (final page in pages)
            [for (final key in page) CollectionItem.bare(key)],
        ]),
      });
      final search = ReactionSearch(all, set: set);
      addTearDown(all.dispose);
      addTearDown(search.dispose);
      await search.search('q');
      await pumpEventQueue();
      expect(search.results.value.id, const CollectionId.query('q'));
      return _of(search.results.value);
    }

    test('finds only reactions of the set and custom emoji', () async {
      expect(
        await found([
          [fire.key, like.key, cat.key],
        ]),
        [like, cat],
      );
    });

    test('names the reaction as the set does, whatever tone or form was '
        'found, once', () async {
      expect(
        await found([
          const [
            ContentKey.unicode('👍🏽'),
            ContentKey.unicode('👍'),
            ContentKey.unicode('❤️'),
          ],
        ]),
        [like, heart],
      );
    });

    test("adds the packs' custom emoji that stand for what was found or are "
        'named so', () async {
      final packs = FakeCollectionSource([
        FakeCollectionSpec(
          const CollectionId.set('p'),
          pages: FakePages([
            [
              CollectionItem.described(
                ContentDescriptor(key: cat.key, emoji: '🔥'),
              ),
              CollectionItem.described(
                ContentDescriptor(key: dog.key, spokenName: 'Quick dog'),
              ),
              CollectionItem.described(
                const ContentDescriptor(key: ContentKey.document('no')),
              ),
            ],
          ]),
        ),
      ]);
      await packs.load(const CollectionId.set('p'));
      final all = FakeSearchSource({
        'q': FakePages([
          [CollectionItem.bare(like.key), CollectionItem.bare(fire.key)],
        ]),
      });
      final search = ReactionSearch(all, set: const [like], packs: packs);
      addTearDown(packs.dispose);
      addTearDown(all.dispose);
      addTearDown(search.dispose);
      await search.search('q');
      expect(_of(search.results.value), [like, cat, dog]);
    });

    test('reads on by itself while a page has few of them', () async {
      expect(
        await found([
          [fire.key],
          [party.key],
          [like.key],
        ]),
        [like],
      );
    });
  });
}
