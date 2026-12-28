import 'dart:io';

import 'package:attach_sheet/src/debug/attach_edit_op.dart';
import 'package:content_model/content_model.dart'
    show ChatDiagnostics, ChatEventCategory, ChatEventLevel;

/// A folder of the cache the attach flow writes into and tidies up after
/// itself: the prepared uploads and the captures, or the excerpts of
/// `AttachVideoEditing.excerpts`. Nothing else is in it.
///
/// Each file is deleted by what made it. One is left behind only when the
/// app is killed before that, and the [sweep] of the next start takes it.
final class AttachWorkFiles {
  /// The files in [directory] (none at an empty path, as on the web), of
  /// which those written since [startedAt] are this run's. Make it before
  /// anything of the run writes there.
  AttachWorkFiles(this.directory, {DateTime? startedAt})
    : startedAt = startedAt ?? DateTime.now();

  /// The folder's path; it need not be there.
  final String directory;

  /// When this run began: its own files are never swept, as an open surface
  /// or a preparation may be at them without naming them yet.
  final DateTime startedAt;

  // A file system may tell the time of a write from a coarser clock.
  static const Duration _precision = Duration(milliseconds: 100);

  static Future<Set<String>> _nothing() async => const {};

  /// Deletes the files of earlier runs that nothing names. [named] answers the
  /// path of every file a publish job, a message, a draft or an open surface
  /// reads; the folder may have moved since, so only their names count. It
  /// must fail when it cannot read one of them: then nothing is deleted.
  ///
  /// | Written | Named | |
  /// | --- | --- | --- |
  /// | in an earlier run | no | deleted |
  /// | in an earlier run | yes | kept |
  /// | in this run | either | kept |
  /// | any | cannot be told | kept, and so is every other |
  Future<void> sweep([Future<Set<String>> Function() named = _nothing]) async {
    if (directory.isEmpty) return;
    try {
      // Listed first: the work of asking is for a folder with something in it.
      final old = await _ofEarlierRuns();
      if (old.isEmpty) return;
      final kept = {for (final path in await named()) nameOf(path)};
      var gone = 0;
      for (final file in old) {
        if (kept.contains(nameOf(file.path))) continue;
        if (await _delete(file)) gone++;
      }
      ChatDiagnostics.current.emit(
        ChatEventLevel.debug,
        ChatEventCategory.attach,
        AttachEditOp.filesSwept,
        fields: () => {'files': gone},
      );
    } on Object catch (error, stackTrace) {
      _tell(error, stackTrace);
    }
  }

  Future<List<File>> _ofEarlierRuns() async {
    final folder = Directory(directory);
    if (!folder.existsSync()) return const [];
    final before = startedAt.subtract(_precision);
    final old = <File>[];
    await for (final entry in folder.list(followLinks: false)) {
      if (entry is! File) continue;
      final stat = entry.statSync();
      // A copy can bring the time of its original along; it is new itself.
      if (stat.modified.isBefore(before) && stat.changed.isBefore(before)) {
        old.add(entry);
      }
    }
    return old;
  }

  static Future<bool> _delete(File file) async {
    try {
      await file.delete();
      return true;
    } on FileSystemException catch (error, stackTrace) {
      _tell(error, stackTrace);
      return false;
    }
  }

  /// The file name at the end of [path], whichever way its folders are told
  /// apart.
  static String nameOf(String path) => path.split(RegExp(r'[/\\]')).last;

  static void _tell(Object error, StackTrace stackTrace) =>
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.attach,
        AttachEditOp.fileNotDeleted,
        error: error,
        stackTrace: stackTrace,
      );
}
