import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:attach_sheet/src/prepare/attach_preparation.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart';

/// `mpx_core`'s [MediaPreparation] over an [AttachPreparation]: the
/// preparation stage of a publish job, for items a host sent before
/// preparing them.
///
/// A host that sends at once names each item by
/// [AttachPreparation.inputOf] (a library asset by its key, a file by its
/// path), so the message's row and its local preview appear with the send;
/// the job then prepares each item here, reading its source only now
/// ([AttachPreparation.prepareInput]: a library original leased, prepared
/// and given back). Preparing every picked item before the send instead
/// showed nothing for seconds with tens of items.
///
/// [preparation] is read on the first item, so a host may build it from
/// things it makes later (a device library made on first use, a folder
/// read asynchronously); null refuses every item. Items run at most its
/// [AttachPreparation.concurrency] at a time, in the order they were
/// asked for, so the oldest message's items are read first. A library
/// source that cannot be read fails its item by why
/// ([AttachPreparation.prepareSource]): `sourceLost`, `network` or
/// `unavailable`; one read but not preparable, by the preparer's code
/// (`unreadable` for what the platform could not decode or write).
///
/// A library original sent as a file tells its download from the cloud as
/// its progress; every other item goes from nothing to whole.
final class AttachMediaPreparation implements MediaPreparation {
  /// The publish preparation over what [preparation] answers.
  AttachMediaPreparation(this.preparation);

  /// The attach preparation the items are prepared through.
  final FutureOr<AttachPreparation?> Function() preparation;

  Future<AttachPreparation?>? _$resolved;
  int _$running = 0;
  final Queue<Completer<void>> _$waiting = Queue();

  @override
  PreparationHandle prepare(PreparationInput input, PreparationIntent intent) {
    final handle = _Handle();
    unawaited(_run(handle, input, intent));
    return handle;
  }

  Future<void> _run(
    _Handle handle,
    PreparationInput input,
    PreparationIntent intent,
  ) async {
    final preparation = await (_$resolved ??= Future.sync(this.preparation));
    if (preparation == null) {
      handle.fail(const PreparationFailed('unavailable'));
      return;
    }
    if (_$running >= preparation.concurrency) {
      final turn = Completer<void>();
      _$waiting.add(turn);
      await turn.future;
    }
    _$running++;
    try {
      if (handle.settled) return;
      final PreparedMedia media;
      try {
        media = await preparation.prepareSource(
          input,
          intent,
          onProgress: handle.report,
        );
      } on PreparationFailed catch (error) {
        handle.fail(error);
        return;
      } on CaptureCancelled {
        handle.fail(const PreparationCancelled());
        return;
      } on CaptureException catch (error) {
        handle.fail(PreparationFailed(error.failureCode, cause: error));
        return;
      } on Object catch (error) {
        handle.fail(PreparationFailed('failed', cause: error));
        return;
      }
      await handle.complete(media);
    } finally {
      _$running--;
      if (_$waiting.isNotEmpty) _$waiting.removeFirst().complete();
    }
  }
}

final class _Handle implements PreparationHandle {
  _Handle() {
    _result.future.ignore();
  }

  final ValueNotifier<double> _progress = ValueNotifier(0);
  final Completer<PreparedMedia> _result = Completer();

  bool get settled => _result.isCompleted;

  @override
  ValueListenable<double> get progress => _progress;

  @override
  Future<PreparedMedia> get result => _result.future;

  void report(double share) {
    if (!settled && share > _progress.value) _progress.value = share;
  }

  void fail(PreparationException error) {
    if (!settled) _result.completeError(error);
  }

  // A result that comes after a cancel is not the caller's: what it wrote
  // is deleted, as a cancel promises.
  Future<void> complete(PreparedMedia media) async {
    if (settled) {
      if (!media.isOriginal && !kIsWeb) {
        try {
          await File(media.path).delete();
        } on FileSystemException {
          // Already gone.
        }
      }
      return;
    }
    _progress.value = 1;
    _result.complete(media);
  }

  @override
  Future<void> cancel() async => fail(const PreparationCancelled());
}
