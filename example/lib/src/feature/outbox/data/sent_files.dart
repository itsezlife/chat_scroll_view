import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_content_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// The file each of the user's own items went out as: the photo re-encoded
/// or the video converted by its preparation, or the file itself when it
/// was sent as it is. A save (or an open) of one's own item reads it before
/// the item's source.
///
/// The source is the original the user picked, which carries its capture
/// date (a photo's EXIF `DateTimeOriginal`, a video's creation time). A
/// gallery dates a saved copy from those bytes, so a copy of the original
/// sat beside the original instead of with the newest items. The message
/// went out as the prepared file, without that date when the preparation
/// re-encoded it; a save gives those bytes, as it gives a received item's.
/// An item sent as it is (as a file, or a picture the policy kept) went
/// out with its date, and keeps it.
///
/// The file is learnt from the publish jobs ([follow]: an item's
/// `PublishItemSnapshot.sent`) and kept in the host's [KeyValueStore] by
/// media key, so it outlives the job and a restart. It lives where the
/// preparation wrote it (the attach work folder), which nothing empties
/// after an upload; one gone answers nothing, and the item's source
/// answers.
///
/// A save asked while the item's preparation still runs waits for it, so
/// it never gives the original of an item that goes out re-encoded. An
/// item whose job ends its preparation with no file (a reuse of an earlier
/// upload, a failure, a cancel) answers nothing.
///
/// An item no message shows any more (an edit replaced it, or the edit that
/// brought it came to nothing) takes its file with it ([letGo]).
final class SentFiles implements LocalContentSource {
  /// The sent files, kept in [store]. The preparation writes in
  /// [workDirectory]: only files in it are ever deleted, since an item sent
  /// as it is goes out as the user's own file.
  SentFiles(this._store, {Future<String> Function()? workDirectory})
    : _workDirectory = workDirectory;

  final KeyValueStore _store;
  final Future<String> Function()? _workDirectory;

  /// The store namespace the files live under: one value per media key,
  /// the file's path as written (user content: never logged).
  static const String namespace = 'demo_outbox.sent_files';

  /// The schema version of a written value.
  static const int version = 1;

  // The store key of an item's thumbnail file: its file's, and this.
  static const String _thumbnailSuffix = '.thumbnail';

  // Learnt in this run; the store holds the rest.
  final Map<MediaKey, String> _$paths = {};

  final Map<MediaKey, String> _$thumbnails = {};

  // The items whose preparation runs: a read of one waits here.
  final Map<MediaKey, Completer<void>> _$pending = {};

  // The items seen in a job, and the reads of one not seen yet.
  final Set<MediaKey> _$seen = {};
  final Map<MediaKey, Completer<void>> _$expected = {};

  /// How long [whenSent] waits for a job of an item no job had yet: a row can
  /// ask for its content a moment before the engine tells of its job.
  static const Duration jobWait = Duration(seconds: 2);

  /// Learns each item's sent file from [jobs] (the engine's `watchJobs`)
  /// until the subscription is cancelled.
  StreamSubscription<List<PublishJobSnapshot>> follow(
    Stream<List<PublishJobSnapshot>> jobs,
  ) => jobs.listen(_learn);

  void _learn(List<PublishJobSnapshot> jobs) {
    final preparing = <MediaKey>{};
    for (final job in jobs) {
      for (final item in job.items) {
        _$seen.add(item.key);
        switch (item) {
          case PublishItemSnapshot(
            sent: PreparedMedia(:final path, bytes: null, :final thumbnailPath),
          ):
            _keep(item.key, path);
            if (thumbnailPath != null) _keepThumbnail(item.key, thumbnailPath);
          case PublishItemSnapshot(
            state: PublishItemState$Waiting() || PublishItemState$Preparing(),
          ):
            preparing.add(item.key);
            _$pending.putIfAbsent(item.key, Completer.new);
          case _:
            break;
        }
      }
    }
    // An item no longer preparing (it has a file now, its job reused an
    // upload, failed, or went): a read waiting on it goes on.
    for (final key in [..._$pending.keys]) {
      if (preparing.contains(key)) continue;
      _$pending.remove(key)?.complete();
    }
    for (final key in [..._$expected.keys]) {
      if (_$seen.contains(key)) _$expected.remove(key)?.complete();
    }
  }

  /// The path of the file [key] went out as, once its preparation is over;
  /// null when that made none, or when the file is gone.
  Future<String?> whenSent(MediaKey key) async {
    final path = await _pathOf(key, expectsJob: true);
    return path != null && await $isLocalFile(path) ? path : null;
  }

  Future<String?> _pathOf(MediaKey key, {bool expectsJob = false}) async {
    while (true) {
      await _$pending[key]?.future;
      if (_$paths[key] ?? await _read(key) case final path?) return path;
      // Its job can have come up during the read.
      if (_$pending.containsKey(key)) continue;
      if (!expectsJob || _$seen.contains(key)) return _$paths[key];
      final expected = _$expected[key] ??= Completer();
      final timer = Timer(jobWait, () {
        _$expected.remove(key);
        if (!expected.isCompleted) expected.complete();
      });
      await expected.future;
      timer.cancel();
      if (!_$seen.contains(key)) return null;
    }
  }

  void _keep(MediaKey key, String path) {
    if (_$paths[key] == path) return;
    _$paths[key] = path;
    unawaited(_write(key, path));
  }

  void _keepThumbnail(MediaKey key, String path) {
    if (_$thumbnails[key] == path) return;
    _$thumbnails[key] = path;
    unawaited(_write(key, path, suffix: _thumbnailSuffix));
  }

  /// Deletes what the preparation of each of [keys] wrote, and forgets it.
  Future<void> letGo(Set<MediaKey> keys) async {
    final directory = await _workDirectory?.call();
    for (final key in keys) {
      final files = [
        _$paths.remove(key) ?? await _stored(key),
        _$thumbnails.remove(key) ??
            await _stored(key, suffix: _thumbnailSuffix),
      ];
      try {
        for (final suffix in ['', _thumbnailSuffix]) {
          await _store.remove(namespace, '${_keyOf(key)}$suffix');
        }
        if (directory == null || directory.isEmpty) continue;
        for (final path in files.nonNulls) {
          if (path.startsWith('$directory/')) await $deleteLocalFile(path);
        }
      } on Object {
        // The file stays in the work folder, a cache the system may empty.
      }
    }
  }

  /// The paths the item [key] went out as, its thumbnail's among them; none
  /// for one that has none yet. Fails when they cannot be read: whether there
  /// are any is then not known.
  Future<Set<String>> pathsOf(MediaKey key) async => {
    for (final (known, suffix) in [
      (_$paths[key], ''),
      (_$thumbnails[key], _thumbnailSuffix),
    ])
      ?known ?? await _named(key, suffix),
  };

  Future<String?> _named(MediaKey key, String suffix) async =>
      switch (await _store.read(namespace, '${_keyOf(key)}$suffix')) {
        null => null,
        StoredValue(:final value, version: version) => value,
        StoredValue(:final version) => throw FormatException(
          'A sent file of version $version',
        ),
      };

  Future<void> _write(MediaKey key, String path, {String suffix = ''}) async {
    try {
      await _store.write(
        namespace,
        '${_keyOf(key)}$suffix',
        StoredValue(path, version: version),
      );
    } on Object catch (error, stackTrace) {
      // Kept for this run only: after a restart the item saves from its
      // source.
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.save,
        ChatSaveOp.ownItemRead,
        stackTrace: stackTrace,
        correlation: ChatCorrelation(mediaKey: key.encoded),
        fields: () => {
          'from': 'notKept',
          'errorType': ChatEvent.clip(error.runtimeType.toString()),
        },
      );
    }
  }

  /// The file [key] was sent as, lent in place (its release never deletes
  /// it); null for a key not known here, or whose file is gone. Waits for
  /// an item whose preparation runs.
  @override
  Future<FetchedContent?> localContentOf(MediaKey key) async {
    final began = DateTime.now();
    final pending = _$pending[key];
    final path = await _pathOf(key);
    final waitedMs = DateTime.now().difference(began).inMilliseconds;
    final present = path != null && await $isLocalFile(path);
    if (path != null || pending != null) {
      ChatDiagnostics.current.emit(
        ChatEventLevel.debug,
        ChatEventCategory.save,
        ChatSaveOp.ownItemRead,
        correlation: ChatCorrelation(mediaKey: key.encoded),
        fields: () => {
          'from': present ? 'sent' : (path == null ? 'noneSent' : 'gone'),
          if (pending != null) 'waitedMs': waitedMs,
        },
      );
    }
    return present ? FetchedContent.file(path) : null;
  }

  /// Where the file [key] was sent as is on the device; null for a key not
  /// known here, or whose file is gone. Waits for nothing: a list of files
  /// asks for many at once, and one still being prepared has no file yet.
  Future<String?> pathOf(MediaKey key) async =>
      switch (_$paths[key] ?? await _read(key)) {
        final path? when await $isLocalFile(path) => path,
        _ => null,
      };

  Future<String?> _read(MediaKey key) async => switch (await _stored(key)) {
    final path? => _$paths[key] = path,
    null => null,
  };

  Future<String?> _stored(MediaKey key, {String suffix = ''}) async {
    final StoredValue? stored;
    try {
      stored = await _store.read(namespace, '${_keyOf(key)}$suffix');
    } on Object {
      return null;
    }
    return switch (stored) {
      StoredValue(:final value, version: version) when value.isNotEmpty =>
        value,
      _ => null,
    };
  }

  // A store key holds only letters, digits, `_`, `.` and `-`: the media
  // key's encoded form in hex.
  static String _keyOf(MediaKey key) => [
    for (final byte in utf8.encode(key.encoded))
      byte.toRadixString(16).padLeft(2, '0'),
  ].join();
}
