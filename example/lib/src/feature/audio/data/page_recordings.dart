import 'package:chat_scroll_view_example/src/feature/audio/platform/recorded_files.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_content_source.dart';
import 'package:content_assets/content_assets.dart' show MediaKeyContent;
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show FetchedContent, MediaKey;
import 'package:mpx_player/mpx_player.dart';

/// The user's own recordings a web page holds, by their content's key: an
/// object of the page is no file, and it goes with the page.
///
/// A recording in a file is the outgoing media's to lend.
final class PageRecordings implements LocalContentSource {
  /// None yet. [read] reads the page's own object a recording is in; null for
  /// one that is gone.
  PageRecordings({Future<Uint8List?> Function(Uri page)? read})
    : _read = read ?? $recordingBytes;

  final Future<Uint8List?> Function(Uri page) _read;
  final Map<ContentKey, Uri> _$pages = {};

  /// The recording [key] is in the page's own object [page].
  void keep(ContentKey key, Uri page) => _$pages[key] = page;

  /// The recordings the page holds, everything else as [otherwise] says.
  PlayerSourcesOf route(PlayerSourcesOf otherwise) =>
      (key) => switch (_$pages[key.contentKey]) {
        final page? => Future.value([PlayerSource.local(page)]),
        null => otherwise(key),
      };

  @override
  Future<FetchedContent?> localContentOf(MediaKey key) async =>
      switch (_$pages[key.contentKey]) {
        final page? => switch (await _read(page)) {
          final bytes? => FetchedContent.bytes(bytes),
          null => null,
        },
        null => null,
      };
}
