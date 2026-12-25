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
final class DemoSentFiles implements LocalContentSource {
  /// The sent files, kept in [store].
  DemoSentFiles(this._store);

  final KeyValueStore _store;

  /// The store namespace the files live under: one value per media key,
  /// the file's path as written (user content: never logged).
  static const String namespace = 'demo_outbox.sent_files';

  /// The schema version of a written value.
  static const int version = 1;

  // Learnt in this run; the store holds the rest.
  final Map<MediaKey, String> _$paths = {};

  // The items whose preparation runs: a read of one waits here.
  final Map<MediaKey, Completer<void>> _$pending = {};

  /// Learns each item's sent file from [jobs] (the engine's `watchJobs`)
  /// until the subscription is cancelled.
  StreamSubscription<List<PublishJobSnapshot>> follow(
    Stream<List<PublishJobSnapshot>> jobs,
  ) => jobs.listen(_learn);

  void _learn(List<PublishJobSnapshot> jobs) {
    final preparing = <MediaKey>{};
    for (final job in jobs) {
      for (final item in job.items) {
        switch (item) {
          case PublishItemSnapshot(
            sent: PreparedMedia(:final path, bytes: null),
          ):
            _keep(item.key, path);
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
  }

  void _keep(MediaKey key, String path) {
    if (_$paths[key] == path) return;
    _$paths[key] = path;
    unawaited(_write(key, path));
  }

  Future<void> _write(MediaKey key, String path) async {
    try {
      await _store.write(
        namespace,
        _keyOf(key),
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
    if (pending != null) await pending.future;
    final path = _$paths[key] ?? await _read(key);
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

  Future<String?> _read(MediaKey key) async {
    final StoredValue? stored;
    try {
      stored = await _store.read(namespace, _keyOf(key));
    } on Object {
      return null;
    }
    return switch (stored) {
      StoredValue(:final value, version: version) when value.isNotEmpty =>
        _$paths[key] = value,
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
