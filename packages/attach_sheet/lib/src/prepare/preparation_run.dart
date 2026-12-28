import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart';

/// One item's preparation as a [PreparationHandle], over work written as one
/// call: the source leased, prepared by a handle of its own ([follow]) and
/// given back.
///
/// A cancel stops what is followed and completes once the work has let go of its
/// source. Files that come after it are deleted.
@internal
final class PreparationRun implements PreparationHandle {
  /// Starts [work]. What it throws fails the item as it is.
  PreparationRun(Future<PreparedMedia> Function(PreparationRun run) work) {
    _result.future.ignore();
    _ended = _run(work);
  }

  /// Told when the item is cancelled.
  final CancellationToken cancellation = CancellationToken();

  final ValueNotifier<double> _progress = ValueNotifier(0);
  final Completer<PreparedMedia> _result = Completer();
  late final Future<void> _ended;
  PreparationHandle? _followed;

  @override
  ValueListenable<double> get progress => _progress;

  @override
  Future<PreparedMedia> get result => _result.future;

  Future<void> _run(
    Future<PreparedMedia> Function(PreparationRun run) work,
  ) async {
    try {
      // After the constructor, whatever the work does first.
      await null;
      final media = await work(this);
      if (_result.isCompleted) return await _delete(media);
      _progress.value = 1;
      _result.complete(media);
    } on Object catch (error, stackTrace) {
      if (!_result.isCompleted) _result.completeError(error, stackTrace);
    }
  }

  /// Tells how much of the item is done where nothing followed tells it: the
  /// download of its original. Never backwards, and whole only with the result.
  void report(double share) {
    if (_result.isCompleted) return;
    if (share < 1 && share > _progress.value) _progress.value = share;
  }

  /// Starts [start]'s preparation and answers its result: its progress is the
  /// item's, and a cancel reaches it. Throws once the item is cancelled.
  Future<PreparedMedia> follow(PreparationHandle Function() start) async {
    if (cancellation.isCancelled) throw const PreparationCancelled();
    final handle = _followed = start();
    void tell() => report(handle.progress.value);

    handle.progress.addListener(tell);
    try {
      return await handle.result;
    } finally {
      handle.progress.removeListener(tell);
    }
  }

  @override
  Future<void> cancel() async {
    if (_result.isCompleted) return;
    cancellation.cancel();
    final followed = _followed;
    _result.completeError(const PreparationCancelled());
    if (followed == null) return;
    await followed.cancel();
    await _ended;
  }

  // What came after the cancel is nobody's.
  static Future<void> _delete(PreparedMedia media) async {
    if (kIsWeb) return;
    for (final path in [
      if (!media.isOriginal) media.path,
      ?media.thumbnailPath,
    ]) {
      try {
        await File(path).delete();
      } on FileSystemException {
        // Already gone.
      }
    }
  }
}

/// A preparer's job as a [PreparationHandle]; its failures come through as
/// they are.
@internal
final class PreparationJobHandle implements PreparationHandle {
  /// The handle of [_job].
  PreparationJobHandle(this._job) : _progress = ValueNotifier(_job.latest) {
    _job.progress.listen((share) => _progress.value = share);
  }

  final PreparationJob _job;
  final ValueNotifier<double> _progress;

  @override
  ValueListenable<double> get progress => _progress;

  @override
  Future<PreparedMedia> get result => _job.result;

  @override
  Future<void> cancel() => _job.cancel();
}
