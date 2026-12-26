import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/library_sources.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';

/// The packs the in-process server keeps and the files of its messages, and
/// its handlers over them. Each
/// request goes the way of every other one ([ChatServerRequests]).
final class ChatServerLibrary {
  /// The [packs] an account starts with and every piece of [content] there
  /// is, a clip of no pack among it. [files] are the photos and documents its
  /// messages carry: described and stored as the content is, found by no
  /// search.
  ChatServerLibrary({
    required List<Pack> packs,
    required List<BundledItem> content,
    required ChatServerRequests requests,
    List<BundledItem> files = const [],
  }) : _packs = packs,
       _content = {for (final item in content) item.key: item},
       _files = {for (final file in files) file.key: file},
       _requests = requests;

  final List<Pack> _packs;
  final Map<ContentKey, BundledItem> _content;
  final Map<ContentKey, BundledItem> _files;
  final ChatServerRequests _requests;

  /// [limit] of the account's packs after the cursor [after].
  Future<LibraryPage<PackHeader>> installed({
    required int limit,
    PageToken? after,
  }) => _requests.answer(
    ChatServerRequest.installedPacks,
    () => _page(
      [for (final pack in _packs) (id: pack.id, title: pack.title)],
      limit,
      after,
    ),
  );

  /// The pack [id]; null when there is none.
  Future<Pack?> pack(PackId id) =>
      _requests.answer(ChatServerRequest.pack, () => _packOf(id));

  /// [limit] of what the pack [id] holds after the cursor [after]; nothing of
  /// one there is not.
  Future<LibraryPage<ContentDescriptor>> contents(
    PackId id, {
    required int limit,
    PageToken? after,
  }) => _requests.answer(
    ChatServerRequest.packContents,
    () => _page(_packOf(id)?.items ?? const [], limit, after),
  );

  /// [limit] of the content that stands for [query] or is called by it, after
  /// the cursor [after].
  Future<LibraryPage<ContentDescriptor>> search(
    String query, {
    required int limit,
    PageToken? after,
  }) => _requests.answer(ChatServerRequest.searchContent, () {
    final wanted = query.trim().toLowerCase();
    return _page(
      [
        for (final item in _content.values)
          if (item.descriptor case final descriptor
              when descriptor.emoji == wanted ||
                  (descriptor.spokenName?.toLowerCase().contains(wanted) ??
                      false))
            descriptor,
      ],
      limit,
      after,
    );
  });

  /// What each of [keys] is; one the server does not have is left out.
  Future<Map<ContentKey, ContentDescriptor>> describe(
    Iterable<ContentKey> keys,
  ) => _requests.answer(
    ChatServerRequest.describeContent,
    () => {for (final key in keys) key: ?descriptorOf(key)},
  );

  /// What [key] is, for the server's own use: the line its chat list names a
  /// sticker or a photo by.
  ContentDescriptor? descriptorOf(ContentKey key) => _stored(key)?.descriptor;

  /// The file of the app bundle that stands for the stored bytes of [key].
  String? fileOf(ContentKey key) => _stored(key)?.assetPath;

  BundledItem? _stored(ContentKey key) => _content[key] ?? _files[key];

  Pack? _packOf(PackId id) {
    for (final pack in _packs) {
      if (pack.id == id) return pack;
    }
    return null;
  }

  // A cursor is how many came before.
  static LibraryPage<T> _page<T>(List<T> all, int limit, PageToken? after) {
    final start = switch (after) {
      final after? => int.parse(after.value),
      null => 0,
    };
    final end = start + limit;
    return LibraryPage(
      all.skip(start).take(limit).toList(),
      next: end < all.length ? PageToken('$end') : null,
    );
  }
}
