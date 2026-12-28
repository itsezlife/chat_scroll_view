import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/host/attach_caption_dock.dart';
import 'package:attach_sheet/src/host/attach_caption_popup.dart';
import 'package:attach_sheet/src/host/attach_discard_question.dart';
import 'package:attach_sheet/src/panel/attach_interaction.dart';
import 'package:attach_sheet/src/panel/attach_timer_range.dart';
import 'package:attach_sheet/src/policy/attach_sheet_policy.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' hide RichText;
import 'package:mpx_library/mpx_library.dart';

/// What the host knew when it opened the sheet.
@immutable
final class AttachSheetOpening {
  /// An opening; [keyboardWasUp] when the host's keyboard was showing, and
  /// the attach button's [anchor] in the sheet's coordinates.
  const AttachSheetOpening({this.keyboardWasUp = false, this.anchor});

  /// Whether the keyboard was up when the attach button was pressed. The
  /// host parks it before opening; the sheet may ask for it back after it
  /// closes ([AttachSheetPolicy.keyboardReopenDelay]).
  final bool keyboardWasUp;

  /// The attach button's rect, which a card on a wide screen points at;
  /// null to centre the card at the bottom.
  final Rect? anchor;
}

/// The **attach sheet host** seam: what the sheet tells its host and asks
/// of it.
///
/// Not sealed and every member has a default, so a host overrides only what
/// it needs: [opened] and [closed] to park its input method and panel
/// presentation while the sheet is up, [restoreKeyboard] to raise the
/// keyboard again, and [confirmDiscard] to ask the discard question in its
/// own dialog, [interaction] for feedback, [pickSchedule] for its schedule
/// picker and [openExternalPicker] for the platform's own picker.
base class AttachSheetHost {
  /// A host that does nothing on open and close and asks the stock
  /// question.
  const AttachSheetHost();

  /// Whether the sheet's glass samples the sheet: its background and page
  /// are the glass source the bars over them read, a capture drawn again
  /// only when what lies under a bar changes. Off, each glass filters the
  /// scene behind it on every frame. On by default.
  bool get samplesGlass => true;

  /// The sheet started to open.
  void opened(AttachSheetOpening opening) {}

  /// The sheet finished closing.
  void closed(AttachSheetOpening opening) {}

  /// The sheet did [interaction]; the host gives its own feedback.
  void interaction(AttachInteraction interaction) {}

  /// Asks the user when to send, in the host's picker; null when they
  /// cancel. The default offers no picker.
  Future<SendSchedule?> pickSchedule(BuildContext context) async => null;

  /// How long a photo or a video may be kept after it is opened, in the order
  /// they are offered where the limits allow a timer; keeping it for good is
  /// offered after them.
  List<AttachTimer> get timers => const [
    AttachTimer.once(),
    AttachTimer.after(Duration(seconds: 3)),
    AttachTimer.after(Duration(seconds: 10)),
    AttachTimer.after(Duration(seconds: 30)),
  ];

  /// The times of the user's own that a confirm box offers after [timers], the
  /// one it proposes first; null offers none.
  AttachTimerRange? get timerRange => const AttachTimerRange();

  /// Opens the platform's own picker (the overflow menu's "open in an
  /// external app"); the host adds what comes back.
  void openExternalPicker() {}

  /// Raise the keyboard again: the sheet closed and the policy brings back
  /// a keyboard that was up at open.
  void restoreKeyboard() {}

  /// The caption's text controller, for a host whose caption draws inline
  /// content (custom and animated emoji) as its composer does; null for
  /// plain text, inline content drawn as its alternative text. The sheet
  /// owns and disposes it.
  ComposerTextController? createCaptionText() => null;

  /// The dock under a caption bar for [caption]: the keyboard's place and
  /// the panel (an emoji page) that can take it, the host's composer stack.
  /// Asked once per bar (the sheet's, the viewer's); the bar disposes it.
  /// Null for no panel and no button: the bar stands on the safe area and
  /// on the keyboard's inset.
  AttachCaptionDock? createCaptionDock(ComposerController caption) => null;

  /// The emoji panel that floats over a confirm box for its [caption]; the box
  /// disposes it. Null for none: the caption then has no emoji button.
  AttachCaptionPopup? createCaptionPopup(ComposerController caption) => null;

  /// The clipboard of a confirm box's caption; null leaves the caption on the
  /// platform's plain text, and nothing but text is pasted into it.
  RichClipboard? get captionClipboard => null;

  /// The files of [media] pasted into the caption of a confirm box, which
  /// takes them as it takes a drop. What cannot be read is left out, and the
  /// host tells it.
  Future<List<IntakeFile>> filesOfPasted(List<PastedMedia> media) async =>
      const [];

  /// Ask whether to drop a non-empty selection, in [wording]; true drops it
  /// and closes the sheet. The default shows [AttachDiscardQuestion].
  Future<bool> confirmDiscard(
    BuildContext context,
    AttachDiscardWording wording,
  ) => AttachDiscardQuestion.show(context, wording);
}
