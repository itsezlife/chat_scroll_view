import 'package:content_model/content_model.dart';

/// The operations of the diagnostics events the panel presentation emits
/// through `ChatDiagnostics.current`.
///
/// Closed: an operation is added here with the path that emits it. Names are
/// stable, since logs filter by them.
enum PanelPresentationOp implements DiagnosticOp {
  /// The keyboard-replacement slot's occupancy hold began or ended (debug,
  /// category `overlay`): the `phase` (`start`, `end`) and the held
  /// `heightPx`.
  occupancyHold,

  /// A show chose the panel's kind, or a visible panel switched to another
  /// (debug, category `presentation`): the `kind`, `chosenBy` (`policy` or
  /// `host`), and the window it was chosen for (`windowClass`,
  /// `windowWidthPx`, `windowHeightPx`).
  kindChosen,

  /// The keyboard-replacement panel resolved its resting content height, on
  /// an open from idle or a turn of the window (debug, category
  /// `presentation`): `heightPx` (without the safe area), `safePx`, `source`
  /// (`stored`: the keyboard height remembered for the orientation;
  /// `keyboard`: the keyboard up beneath the panel; `fallback`: the tuning's
  /// fallback for the window and platform), `windowHeightPx`, and
  /// `refusedPx` when a stored height was passed over as too tall for the
  /// window.
  slotHeight,

  /// A settled keyboard reading too tall for its window to be a keyboard was
  /// neither remembered nor used to size the panel (warning, category
  /// `presentation`; once per distinct reading): `heightPx` (without the
  /// safe area), `ceilingPx`, `windowHeightPx`. A platform that reads a
  /// keyboard frame of nothing as the whole screen reports it here.
  keyboardRefused,
}
