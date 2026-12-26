import 'package:chat_scroll_view_example/src/backend/library_sources.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// The packs of stickers and custom emoji the server keeps, asked for by the
/// signed-in user.
///
/// Every answer is the server's, asked when it is wanted: nothing here is
/// known before that. What a slow or a failed one comes to is each seam's own
/// state (`loading`, `failed`); a request that is a plain future fails with
/// [AccountLibraryUnreachable] when the server cannot be reached.
///
/// A source is kept for as long as the library, and freed with it; a
/// [search] is its caller's.
abstract interface class AccountLibrary {
  /// A library with nothing in it, for a server that keeps no packs.
  factory AccountLibrary.none() = AccountLibrary$None;

  /// The packs the server has the account with, in its order.
  AccountPackList get installed;

  /// Any pack by its id, the account's or not.
  PackSource get packs;

  /// A new search of the packs' content, by what it stands for or is called.
  SearchSource search();

  /// What a bare key is: a sticker or a document of a message, a clip of no
  /// pack.
  ContentResolver get contents;

  /// Where the app bundle holds the file of [key], a pack's or a message's
  /// (a photo, a document); null for content whose
  /// file is not in it. The bundle is on the device: this is no request, and
  /// is answered with the server cut off.
  Future<String?> fileOf(ContentKey key);

  /// Lets the sources go. Idempotent.
  void dispose();
}

/// The server of an [AccountLibrary] was not reached, or could not answer
/// now: asked again later, it may.
@immutable
final class AccountLibraryUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const AccountLibraryUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => switch (cause) {
    final cause? => 'The packs were not answered: $cause',
    null => 'The packs were not answered',
  };
}

/// The [AccountLibrary] of a server that keeps no packs: every request is
/// answered, and the answer is nothing.
final class AccountLibrary$None implements AccountLibrary, ContentResolver {
  static Future<LibraryPage<T>> _nothing<T>(PageToken? after) async =>
      const LibraryPage([]);

  @override
  late final AccountPackList installed = AccountPackList$Requested(
    list: _nothing,
    contents: (_) => _nothing,
  );

  @override
  late final PackSource packs = CachingPackSource((_) async => null);

  @override
  SearchSource search() => SearchSource$Requested((_) => _nothing);

  @override
  ContentResolver get contents => this;

  @override
  Future<Map<ContentKey, ContentDescriptor>> resolve(
    Iterable<ContentKey> keys,
  ) async => const {};

  @override
  Future<String?> fileOf(ContentKey key) async => null;

  @override
  void dispose() {
    installed.dispose();
    packs.dispose();
  }
}
