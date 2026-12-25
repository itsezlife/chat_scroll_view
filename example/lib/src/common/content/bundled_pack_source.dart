import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';
import 'package:listen/listen.dart' as listen;

/// A source that lists one bundled pack as an installed collection, loaded
/// from the start: everything it holds is in the bundle, so there is nothing
/// to wait for and no page after the first.
final class BundledPackSource implements CollectionSource {
  /// Creates a source of the collection [id], titled [title], of [items].
  BundledPackSource({
    required CollectionId id,
    required String title,
    required Iterable<BundledItem> items,
  }) : _collections = listen.ValueNotifier(
         List.unmodifiable([
           Collection(
             id: id,
             metadata: CollectionMetadata(
               title: title,
               flags: CollectionFlags.installed,
             ),
             contents: CollectionContents.loaded([
               for (final item in items)
                 CollectionItem.described(item.descriptor),
             ]),
           ),
         ]),
       );

  final listen.ValueNotifier<List<Collection>> _collections;

  @override
  listen.ValueListenable<List<Collection>> get collections => _collections;

  @override
  Future<void> load(CollectionId id) async {}

  @override
  Future<void> loadMore(CollectionId id) async {}

  @override
  void dispose() => _collections.dispose();
}
