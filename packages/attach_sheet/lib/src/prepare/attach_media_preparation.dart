import 'dart:async';
import 'dart:collection';

import 'package:attach_sheet/src/prepare/attach_preparation.dart';
import 'package:attach_sheet/src/prepare/preparation_run.dart';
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
/// asked for, so the oldest message's items are read first; edited videos wait
/// for each other instead, one at a time, so a long one holds nothing else up.
/// The progress is the item's own, and a cancel stops the work, deletes what
/// it wrote and gives the source back. A library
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
  final _Turns _$turns = _Turns();
  final _Turns _$editedVideos = _Turns();

  @override
  PreparationHandle prepare(PreparationInput input, PreparationIntent intent) =>
      PreparationRun((run) => _run(run, input, intent));

  Future<PreparedMedia> _run(
    PreparationRun run,
    PreparationInput input,
    PreparationIntent intent,
  ) async {
    final preparation = await (_$resolved ??= Future.sync(this.preparation));
    if (preparation == null) throw const PreparationFailed('unavailable');
    final (turns, most) = input.edits == null
        ? (_$turns, preparation.concurrency)
        : (_$editedVideos, 1);
    await turns.take(most);
    try {
      return await run.follow(() => preparation.startSource(input, intent));
    } on PreparationException {
      rethrow;
    } on CaptureCancelled {
      throw const PreparationCancelled();
    } on CaptureException catch (error) {
      throw PreparationFailed(error.failureCode, cause: error);
    } on Object catch (error) {
      throw PreparationFailed('failed', cause: error);
    } finally {
      turns.pass();
    }
  }
}

// Who runs now, and who waits in the order they came.
final class _Turns {
  int _running = 0;
  final Queue<Completer<void>> _waiting = Queue();

  Future<void> take(int most) async {
    if (_running >= most) {
      final turn = Completer<void>();
      _waiting.add(turn);
      // The turn of the one that passes it on.
      return turn.future;
    }
    _running++;
  }

  void pass() {
    if (_waiting.isEmpty) {
      _running--;
    } else {
      _waiting.removeFirst().complete();
    }
  }
}
