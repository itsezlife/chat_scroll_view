import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/library_sources.dart';
import 'package:content_model/content_model.dart';

/// The packs of the in-process server, every answer a request to its handlers
/// ([ChatServer$Fake.library]).
final class AccountLibrary$Fake implements AccountLibrary, ContentResolver {
  /// The packs of [_server], lists read [pageSize] at a time.
  AccountLibrary$Fake(this._server, {this.pageSize = 50});

  final ChatServer$Fake _server;

  /// How many packs, or pieces of content, a page asks for.
  final int pageSize;

  @override
  late final AccountPackList installed = AccountPackList$Requested(
    list: (after) =>
        _reach(() => _server.library.installed(limit: pageSize, after: after)),
    contents: (id) =>
        (after) => _reach(
          () => _server.library.contents(id, limit: pageSize, after: after),
        ),
  );

  @override
  late final PackSource packs = CachingPackSource(
    (id) => _reach(() => _server.library.pack(id)),
  );

  @override
  SearchSource search() => SearchSource$Requested(
    (query) =>
        (after) => _reach(
          () => _server.library.search(query, limit: pageSize, after: after),
        ),
  );

  @override
  ContentResolver get contents => this;

  @override
  Future<Map<ContentKey, ContentDescriptor>> resolve(
    Iterable<ContentKey> keys,
  ) async =>
      keys.isEmpty ? const {} : _reach(() => _server.library.describe(keys));

  @override
  Future<LibraryFilePart?> file(ContentKey key, {int start = 0, int? end}) =>
      _reach(() => _server.library.file(key, start: start, end: end));

  static Future<T> _reach<T>(Future<T> Function() ask) async {
    try {
      return await ask();
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(AccountLibraryUnreachable(error), stackTrace);
    } on ChatServerRefused catch (error, stackTrace) {
      Error.throwWithStackTrace(AccountLibraryUnreachable(error), stackTrace);
    }
  }

  @override
  void dispose() {
    installed.dispose();
    packs.dispose();
  }
}
