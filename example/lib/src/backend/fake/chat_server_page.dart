import 'package:chat_scroll_view_example/src/backend/library_sources.dart'
    show LibraryPage;
import 'package:content_model/content_model.dart' show PageToken;

/// How the in-process server answers a list a page at a time.
abstract final class ChatServerPage {
  /// [limit] of [all] after the cursor [after], which is how many came before.
  static LibraryPage<T> of<T>(List<T> all, int limit, PageToken? after) {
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
