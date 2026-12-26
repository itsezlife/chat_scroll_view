/// Strings of the record control: what the composer's row says while a voice or
/// a round video is recorded, and the spoken names of its buttons.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class RecordStrings {
  /// Record strings with every member given.
  const RecordStrings({
    required this.slideToCancel,
    required this.releaseToSend,
    required this.cancel,
    required this.pause,
    required this.resume,
    required this.recording,
  });

  /// Tells that a slide along the row cancels. Where it contains [cancel], the
  /// word stays in place and becomes the action as the recording locks.
  final String slideToCancel;

  /// Tells that letting go inside sends and outside cancels, for a control
  /// held with a mouse.
  final String releaseToSend;

  /// The action that throws the recording away.
  final String cancel;

  /// Spoken name of the button that pauses a locked recording.
  final String pause;

  /// Spoken name of the button that goes on with a paused one.
  final String resume;

  /// Spoken while recording, with the [time] recorded as it is shown.
  final String Function(String time) recording;
}
