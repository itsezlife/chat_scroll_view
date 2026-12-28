import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart';
import 'package:l/l.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;
import 'package:mpx_library/mpx_library.dart';

/// The documents the user sent before, over every chat of the message cache:
/// the Files page's **recent files** of kind sent, and its **file search
/// source**.
///
/// - Every message the user sent is looked at for items of kind file,
///   newest message first; a file is dated by its message.
/// - A file is listed only while it is on the device: picking one sends it
///   again from there. One sent twice from the same place is listed once, at
///   its last send.
/// - The messages are read when the recent files are asked for from the
///   start, and kept for the pages and the searches after it: a query typed
///   letter by letter reads nothing. One object serves one open of the sheet.
/// - Messages the cache cannot read are an outcome (`failed`), as both
///   contracts want; one message that does not decode costs its own files
///   only.
final class SentDocumentHistory implements RecentFiles, FileSearchSource {
  /// The files [user] sent, from the messages in [cache]; none while the user
  /// is not known.
  ///
  /// [rowOf] reads a cached message (a [FormatException] for one it cannot
  /// read), [pathOf] answers where an item's file is on the
  /// device, null when it is nowhere, and [monthOf] names the month of a
  /// local date, a search section's header.
  SentDocumentHistory({
    required MessageCache cache,
    required SelfUser? Function() user,
    required IChatMessage Function(CachedMessage message) rowOf,
    required Future<String?> Function(MediaKey key) pathOf,
    required String Function(DateTime local) monthOf,
  }) : _cache = cache,
       _user = user,
       _rowOf = rowOf,
       _pathOf = pathOf,
       _monthOf = monthOf;

  /// How many files a page of a search holds.
  static const int searchPage = 20;

  // Past every message id, and exact in a browser's numbers.
  static const int _lastId = 0x1FFFFFFFFFFFFF;

  final MessageCache _cache;
  final SelfUser? Function() _user;
  final IChatMessage Function(CachedMessage message) _rowOf;
  final Future<String?> Function(MediaKey key) _pathOf;
  final String Function(DateTime local) _monthOf;

  Future<List<_SentFile>>? _$listing;
  final Map<IntakeSource, MediaKey> _$pictures = {};

  @override
  RecentFilesKind get kind => RecentFilesKind.sent;

  /// The key of [file]'s picture, when it is a file listed here that has
  /// one.
  MediaKey? pictureOf(IntakeFile file) => _$pictures[file.source];

  @override
  Future<RecentFilesOutcome> page({
    required int limit,
    FileCursor? cursor,
    FileSort sort = FileSort.date,
  }) async {
    if (limit <= 0) throw ArgumentError.value(limit, 'limit', 'not > 0');
    final List<_SentFile> listing;
    try {
      listing = await _list(again: cursor == null);
    } on Object catch (error, stackTrace) {
      return RecentFilesOutcome.failed(code: _failed(error, stackTrace));
    }
    final (:files, :next) = _cut(
      listing.toList()..sort((a, b) => a.compareTo(b, sort)),
      limit: limit,
      cursor: cursor,
    );
    if (files.isEmpty) return const RecentFilesOutcome.nothing();
    return RecentFilesOutcome.page(
      [for (final sent in files) sent.file],
      order: sort,
      next: next,
    );
  }

  @override
  Future<FileSearchOutcome> search(
    FileSearchQuery query, {
    FileCursor? cursor,
  }) async {
    final List<_SentFile> listing;
    try {
      listing = await _list();
    } on Object catch (error, stackTrace) {
      return FileSearchOutcome.failed(code: _failed(error, stackTrace));
    }
    final matcher = FileNameMatcher(query);
    final (:files, :next) = _cut(
      [
        for (final sent in listing)
          if (matcher.matchesFile(sent.file)) sent,
      ],
      limit: searchPage,
      cursor: cursor,
    );
    if (files.isEmpty) return const FileSearchOutcome.nothing();
    // The files go by date, so a month's are together.
    final months = <String, List<IntakeFile>>{};
    for (final sent in files) {
      months
          .putIfAbsent(_monthOf(sent.date.toLocal()), () => [])
          .add(sent.file);
    }
    return FileSearchOutcome.page([
      for (final MapEntry(:key, :value) in months.entries)
        FileSearchSection(key, value),
    ], next: next);
  }

  // A cursor names the last file given, not an offset: a file sent between
  // two pages would move every offset after it.
  static ({List<_SentFile> files, FileCursor? next}) _cut(
    List<_SentFile> listing, {
    required int limit,
    FileCursor? cursor,
  }) {
    final start = switch (cursor) {
      null => 0,
      final cursor => switch (listing.indexWhere(
        (sent) => sent.id == cursor.value,
      )) {
        // Its message was deleted since: the reading ends.
        < 0 => listing.length,
        final last => last + 1,
      },
    };
    final files = listing.skip(start).take(limit).toList();
    return (
      files: files,
      next: files.isNotEmpty && start + files.length < listing.length
          ? FileCursor(files.last.id)
          : null,
    );
  }

  Future<List<_SentFile>> _list({bool again = false}) async {
    final reading = _$listing = switch (_$listing) {
      final listing? when !again => listing,
      _ => _read(),
    };
    try {
      return await reading;
    } on Object {
      // The next one asks the cache again.
      if (identical(_$listing, reading)) _$listing = null;
      rethrow;
    }
  }

  // Newest first.
  Future<List<_SentFile>> _read() async {
    final user = _user()?.id;
    if (user == null) return const [];
    final sent = <({String id, DateTime date, MediaItem item})>[];
    for (final chat in await _cache.readChats()) {
      final span = await _cache.read(chat, 0, _lastId);
      for (final message in span.messages) {
        for (final item in _filesOf(message, of: user)) {
          sent.add((
            id: '$chat/${message.id}/${item.id}',
            date: message.createdAt,
            item: item,
          ));
        }
      }
    }
    sent.sort(
      (a, b) => switch (b.date.compareTo(a.date)) {
        0 => a.id.compareTo(b.id),
        final order => order,
      },
    );
    final listing = <_SentFile>[];
    final places = <String>{};
    for (final (:id, :date, :item) in sent) {
      final MediaItem(:descriptor) = item;
      // Without a size it could be neither shown nor checked against the
      // chat's limits.
      final size = descriptor.byteSize;
      if (size == null) continue;
      final path = await _pathOf(descriptor.key.mediaKey);
      if (path == null || !places.add(path)) continue;
      final source = IntakeSource.path(path);
      if (descriptor.thumbnail != null) {
        _$pictures[source] = descriptor.key.mediaKey;
      }
      listing.add(
        _SentFile(
          id: id,
          date: date,
          file: IntakeFile(
            source: source,
            name: descriptor.fileName ?? path.split('/').last,
            size: size,
            mimeType: descriptor.mimeType,
            modified: date,
          ),
        ),
      );
    }
    return listing..sort((a, b) => a.compareTo(b, FileSort.date));
  }

  Iterable<MediaItem> _filesOf(CachedMessage message, {required UserId of}) {
    try {
      return switch (_rowOf(message)) {
        ChatMessage$User(:final media) && final row when row.isFrom(of) =>
          media.where((item) => item.kind == MediaItemKind.file),
        _ => const [],
      };
    } on FormatException {
      // The message's text is the user's: only its id is said.
      l.d('Sent documents: message ${message.id} does not decode');
      return const [];
    }
  }

  // The error may quote the storage's values, which are the user's.
  static String _failed(Object error, StackTrace stackTrace) {
    l.w(
      'Sent documents: the messages were not read: ${error.runtimeType}',
      stackTrace,
    );
    return 'cache';
  }
}

final class _SentFile {
  const _SentFile({required this.id, required this.date, required this.file});

  // Its chat, message and item.
  final String id;
  final DateTime date;
  final IntakeFile file;

  // The id last: files of one name and time keep one order in every page.
  int compareTo(_SentFile other, FileSort sort) =>
      switch (sort.compare(file, other.file)) {
        0 => id.compareTo(other.id),
        final order => order,
      };
}
