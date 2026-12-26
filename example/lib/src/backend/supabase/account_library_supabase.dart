import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/library_sources.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_library_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_library_dto.dart';
import 'package:content_model/content_model.dart';

/// The backend's packs, asked as the signed-in user:
///
/// | | RPC |
/// | --- | --- |
/// | the user's packs | `get_installed_packs` |
/// | a pack | `get_pack` |
/// | a page of a pack | `get_pack_contents` |
/// | a search | `search_content` |
/// | what a key is | `describe_content` |
/// | a file | `get_content_file`, then its object in Storage by range |
///
/// Every failure is [AccountLibraryUnreachable] with the [BackendFailure] as
/// its cause: a server not reached, busy, refusing, or answering what is not
/// the function's. So is a project without the library's migration, whose
/// functions are not found: it has not said there are no packs, and is asked
/// again like any server that could not answer.
final class AccountLibrary$Supabase implements AccountLibrary, ContentResolver {
  /// The library [client] answers to [session]'s user, lists read [pageSize]
  /// at a time.
  AccountLibrary$Supabase({
    required BackendClient client,
    required BackendSession session,
    this.pageSize = 50,
  }) : _client = client,
       _session = session;

  final BackendClient _client;
  final BackendSession _session;

  /// How many packs, or pieces of content, a page asks for.
  final int pageSize;

  // Where the files asked for so far are: a player asks for one in many parts.
  final Map<ContentKey, BackendContentFileDto> _$files = {};

  @override
  late final AccountPackList installed = AccountPackList$Requested(
    list: (after) => _reach(
      () async => BackendLibraryAdapter.installedOf(
        await _client.installedPacks(limit: pageSize, cursor: after?.value),
      ),
    ),
    contents: (id) =>
        (after) => _reach(
          () async => BackendLibraryAdapter.pageOf(
            await _client.packContents(
              id.value,
              limit: pageSize,
              cursor: after?.value,
            ),
          ),
        ),
  );

  @override
  late final PackSource packs = CachingPackSource(
    (id) => _reach(
      () async => switch (await _client.pack(id.value)) {
        final pack? => BackendLibraryAdapter.packOf(pack),
        null => null,
      },
    ),
  );

  @override
  SearchSource search() => SearchSource$Requested(
    (query) =>
        (after) => _reach(
          () async => BackendLibraryAdapter.pageOf(
            await _client.searchContent(
              query,
              limit: pageSize,
              cursor: after?.value,
            ),
          ),
        ),
  );

  @override
  ContentResolver get contents => this;

  @override
  Future<Map<ContentKey, ContentDescriptor>> resolve(
    Iterable<ContentKey> keys,
  ) async {
    final wanted = {for (final key in keys) key.encoded}.toList();
    if (wanted.isEmpty) return const {};
    return _reach(() async {
      const most = BackendClient.describedKeysLimit;
      final found = <ContentKey, ContentDescriptor>{};
      for (var at = 0; at < wanted.length; at += most) {
        final described = BackendLibraryAdapter.contentOf(
          await _client.describeContent(
            wanted.sublist(at, math.min(at + most, wanted.length)),
          ),
        );
        for (final item in described) {
          found[item.key] = item;
        }
      }
      return found;
    });
  }

  @override
  Future<LibraryFilePart?> file(ContentKey key, {int start = 0, int? end}) =>
      _reach(() async {
        final file = _$files[key] ?? await _client.contentFile(key.encoded);
        if (file == null) return null;
        _$files[key] = file;
        final BackendContentFileDto(path: _, byteSize: length) = file;
        final from = math.min(start, length);
        final to = math.max(from, math.min(end ?? length, length));
        if (from == to) {
          return LibraryFilePart(Uint8List(0), start: from, length: length);
        }
        final Uint8List bytes;
        try {
          bytes = await _client.downloadContent(
            file.path,
            start: from,
            end: to,
          );
        } on BackendFailure$Refused catch (refusal) {
          if (refusal.slug != 'not_found') rethrow;
          // Taken away since it was found.
          _$files.remove(key);
          return null;
        }
        return LibraryFilePart(
          switch (bytes.length) {
            final came when came == to - from => bytes,
            // The whole file: Storage served no range.
            final came when came == length => Uint8List.sublistView(
              bytes,
              from,
              to,
            ),
            // Another file is there now: joined to the parts taken before, it
            // would be neither.
            final came => throw _changed(key, file, came),
          },
          start: from,
          length: length,
        );
      });

  BackendFailure _changed(
    ContentKey key,
    BackendContentFileDto file,
    int came,
  ) {
    _$files.remove(key);
    return BackendFailure.malformed(
      'download',
      'the file at ${file.path} is ${file.byteSize} bytes, $came came',
    );
  }

  // [ask]ed as the session's user, which a first launch joins as here.
  Future<T> _reach<T>(Future<T> Function() ask) async {
    try {
      await _session.userId();
      return await ask();
    } on BackendFailure catch (error, stackTrace) {
      Error.throwWithStackTrace(AccountLibraryUnreachable(error), stackTrace);
    }
  }

  @override
  void dispose() {
    installed.dispose();
    packs.dispose();
  }
}
