import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:content_assets/content_assets.dart'
    show ContentKeyMedia, MediaKeyContent;
import 'package:content_model/content_model.dart';
import 'package:http/http.dart' as http;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart' show BytesCacheFetcher, MediaLocation;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart' show PlayerSource;

/// Asks for a part of a file: `AccountLibrary.file`, whichever server the app
/// follows now.
typedef AskLibraryFile =
    Future<LibraryFilePart?> Function(ContentKey key, {int start, int? end});

/// The files the account's server keeps, downloaded into the bytes store and
/// read from there: a file the store holds is never asked for again.
///
/// Each goes the way every download of the app goes, the store's fetch
/// adapter, as a ranged resource where the store keeps files: shared by all
/// who want it at once, with progress, and carried on from what came when it
/// was cut off. A store without files (memory, the web) takes it whole.
///
/// | The server | The [fetcher] |
/// | --- | --- |
/// | is slow | waits, as long as the client's timeout |
/// | is not reached | fails for now: asked again |
/// | refuses, or has no such file | fails for good: asked again when the user asks |
final class LibraryFiles {
  /// Files kept in [store], asked for through [ask].
  factory LibraryFiles({
    required IBytesStore store,
    required AskLibraryFile ask,
  }) {
    final client = HttpBytesClient(client: _LibraryTransport(ask));
    return LibraryFiles._(
      store,
      client,
      RangedBytes(store: store, client: client),
    );
  }

  LibraryFiles._(this._store, this._client, this.ranged);

  final IBytesStore _store;
  final HttpBytesClient _client;

  /// The store's ranged resources, a missing part of one read from the
  /// server: what a player reads a clip through.
  final RangedBytes ranged;

  /// The bytes of every key of content.
  late final ContentFetcher fetcher = BytesCacheFetcher(
    store: _store,
    client: _client,
    ranged: ranged,
    locate: (descriptor, part) => switch ((part, descriptor.key.contentKey)) {
      (FetchPart.content, final key?) => MediaLocation('${_urlOf(key)}'),
      // The server keeps no thumbnails: a descriptor carries its preview.
      _ => null,
    },
  );

  /// What a player plays of [content]: the clip or the sound it is, read from
  /// the store and the server by range; nothing for what is neither, or where
  /// the store keeps no ranges.
  List<PlayerSource> playerSourcesOf(ContentDescriptor content) => [
    if (content.mimeType case final mimeType?
        when ranged.isSupported &&
            (mimeType == clipMimeType || mimeType.startsWith('audio/')))
      PlayerSource(
        RangedRequest(
          url: _urlOf(content.key),
          cacheKey: BytesCacheFetcher.cacheKeyOf(
            content.key.mediaKey,
            FetchPart.content,
          ),
          // The one the fetch adapter keeps it in.
          quota: BytesQuota.images,
        ),
        mimeType: mimeType,
      ),
  ];

  /// The type of a clip every platform's player opens.
  static const String clipMimeType = 'video/mp4';

  /// Ends the downloads under way; what came of them stays in the store.
  Future<void> close() async {
    await ranged.close();
    await _client.close();
  }

  static const String _scheme = 'library';

  static Uri _urlOf(ContentKey key) =>
      Uri(scheme: _scheme, host: 'file', pathSegments: [key.encoded]);
}

/// The store's requests as questions to the account's library: the store
/// speaks HTTP, the backend's seam does not.
final class _LibraryTransport extends http.BaseClient {
  _LibraryTransport(this._ask);

  final AskLibraryFile _ask;

  static final RegExp _range = RegExp(r'^bytes=(\d+)-(\d*)$');

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final key = ContentKey.tryParse(request.url.pathSegments.last);
    final wanted = switch (request.headers['range']) {
      final range? => _range.firstMatch(range),
      null => null,
    };
    final start = switch (wanted?[1]) {
      final start? => int.parse(start),
      null => 0,
    };
    final LibraryFilePart? part;
    try {
      part = switch (key) {
        final key? => await _ask(
          key,
          start: start,
          // The last byte's place, in a header; one past it, in the seam.
          end: switch (wanted?[2]) {
            null || '' => null,
            final last => int.parse(last) + 1,
          },
        ),
        null => null,
      };
    } on AccountLibraryUnreachable catch (error) {
      // What a transport says of a server it did not reach.
      throw http.ClientException('$error', request.url);
    } on Exception catch (error, stackTrace) {
      l.w('The file ${request.url} was refused: $error', stackTrace);
      return _answer(request, 403);
    }
    return switch (part) {
      null => _answer(request, 404),
      LibraryFilePart(:final bytes, :final length) when wanted == null =>
        _answer(request, 200, bytes: bytes, length: length),
      LibraryFilePart(:final length) when start >= length => _answer(
        request,
        416,
        range: 'bytes */$length',
      ),
      LibraryFilePart(:final bytes, :final start, :final length) => _answer(
        request,
        206,
        bytes: bytes,
        range: 'bytes $start-${start + bytes.length - 1}/$length',
      ),
    };
  }

  static http.StreamedResponse _answer(
    http.BaseRequest request,
    int status, {
    List<int> bytes = const [],
    int? length,
    String? range,
  }) => http.StreamedResponse(
    Stream.value(bytes),
    status,
    contentLength: length ?? bytes.length,
    request: request,
    headers: {'accept-ranges': 'bytes', 'content-range': ?range},
  );
}
