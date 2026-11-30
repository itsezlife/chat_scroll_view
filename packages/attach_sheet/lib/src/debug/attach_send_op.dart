import 'package:content_model/content_model.dart';

/// The operations of the `attach` diagnostics events: the sheet's way from
/// a pick or a capture to a send, emitted through `ChatDiagnostics.current`.
///
/// Closed: an operation is added here with the path that emits it. Names
/// are stable, since logs filter by them. No event carries user content: a
/// capture is named by its local key (a random id), counts and kinds only
/// otherwise. What follows a send is the outbox's (`accepted`,
/// `jobCreated`, `failed`) and the transfer engine's (`itemStage`).
enum AttachSendOp implements DiagnosticOp {
  /// A camera shot landed in the open's captures (debug): `kind` (`photo`,
  /// `video`), `poster` (whether a recording's still was kept), `captures`
  /// (how many the open holds now); the capture's key as the media key.
  captureStored,

  /// A landed shot went to the selection (debug): `result` (`selected`,
  /// `deselected`, `refused`), `reason` (a refusal's), `selected` (the selection's size
  /// after); the capture's key as the media key.
  captureSelected,

  /// A capture's bytes were let go (debug): `why` (`takenBack`, back from
  /// the camera's viewer; `removed`, off the camera's strip; `unsent`, the
  /// sheet went without it, after its gallery save when it had one;
  /// `afterClose`, it landed after the sheet went); the capture's key as
  /// the media key.
  captureReleased,

  /// A send's camera shots started to go to the device's gallery (info):
  /// `rule` (the policy's `CaptureGallerySave`), `fromCamera` (whether the
  /// send was pressed while the camera was up), `captures` (how many go),
  /// `sent` (of them, how many the send carries), `jobId` (the save job's).
  capturesSaving,

  /// The gallery save of a send's camera shots ended (info; warning when
  /// any failed): `saved`, `cancelled`, `failed` (counts), `missing` (shots
  /// whose bytes were gone before the save), `reason` (the first failure's
  /// `SaveFailure` name), `jobId`.
  capturesSaved,

  /// Send was pressed (info): `result` (`accepted`, `alreadySent`, `empty`,
  /// `captionTooLong`, `denied`, `oneSend`), `items` and `captures` (of
  /// them, camera shots) in the selection.
  sendPressed,

  /// The sheet started to close (debug): `outcome` (`send`, `cancelled`,
  /// `custom`), `covered` (how many surfaces over it, a viewer or the
  /// camera, it closed first).
  sheetClosing,

  /// A sent item's source was read for its preparation (debug; warning
  /// when the source is gone or would not download): `source` (`library`,
  /// `capture`, `other`), `result` (`leased`, `missing`, `downloadFailed`,
  /// `noLibrary`, `asIs`); a capture's key as the media key.
  sourceResolved,
}
