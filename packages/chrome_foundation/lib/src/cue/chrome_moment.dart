/// A **moment**: a named point in the interface that may be felt or heard.
///
/// Code that reaches one names it to the cue door (`ChromeCues.play`) and
/// says nothing about how it feels or sounds: that is the row of the
/// `ChromeCueTable`. The stock ones below are what the chat's packages play;
/// a host adds its own with any other name and a row for it.
///
/// Some stock moments have no cue on any platform. They are named so that a
/// host can give them one without a change at the place that plays them.
extension type const ChromeMoment._(String name) {
  /// A moment. The name must not be empty.
  const ChromeMoment(this.name) : assert(name != '', 'a moment needs a name');

  // --- Messages ---

  /// The server has confirmed a message the user sent. Raised once for a
  /// group of messages, and not for one sent silently.
  static const ChromeMoment messageSent = ChromeMoment('messageSent');

  /// A message arrived in the chat that is open.
  static const ChromeMoment messageReceived = ChromeMoment('messageReceived');

  /// A notice is shown inside the app: a message arrived in another chat, or
  /// in the open one where the platform has no tick for it.
  static const ChromeMoment noticeArrived = ChromeMoment('noticeArrived');

  // --- Recording ---

  /// A recording has really started: the microphone runs.
  static const ChromeMoment recordStarted = ChromeMoment('recordStarted');

  /// The phone was raised to the ear to record: the tone before the
  /// microphone opens. [recordStarted] follows once it does.
  static const ChromeMoment recordRaised = ChromeMoment('recordRaised');

  /// A recording was sent as it stopped.
  static const ChromeMoment recordSent = ChromeMoment('recordSent');

  /// A recording ended without being sent, cancelled or paused.
  static const ChromeMoment recordStopped = ChromeMoment('recordStopped');

  /// A recording was cancelled and dropped.
  static const ChromeMoment recordCancelled = ChromeMoment('recordCancelled');

  /// A recording ended too short to keep.
  static const ChromeMoment recordTooShort = ChromeMoment('recordTooShort');

  /// A held recording locked, and goes on with the finger lifted.
  static const ChromeMoment recordLocked = ChromeMoment('recordLocked');

  /// The record button changed what it records.
  static const ChromeMoment recordKindSwitched = ChromeMoment(
    'recordKindSwitched',
  );

  /// The record button was pressed where the user may not record.
  static const ChromeMoment recordRefused = ChromeMoment('recordRefused');

  /// A held recording was slid past the point where its release cancels.
  static const ChromeMoment recordCancelArmed = ChromeMoment(
    'recordCancelArmed',
  );

  /// A recording paused into its preview.
  static const ChromeMoment recordPaused = ChromeMoment('recordPaused');

  /// A paused recording went on.
  static const ChromeMoment recordResumed = ChromeMoment('recordResumed');

  /// A recorded take was deleted from its preview.
  static const ChromeMoment recordPreviewDeleted = ChromeMoment(
    'recordPreviewDeleted',
  );

  /// A trim handle of a recorded take was grabbed.
  static const ChromeMoment trimHandleGrabbed = ChromeMoment(
    'trimHandleGrabbed',
  );

  // --- Playback ---

  /// A drag around a round video's ring crossed the seam between its end and
  /// its start.
  static const ChromeMoment roundSeamCrossed = ChromeMoment('roundSeamCrossed');

  /// A seek crossed a chapter's start.
  static const ChromeMoment chapterCrossed = ChromeMoment('chapterCrossed');

  /// A seek moved to a finer or a coarser scrub.
  static const ChromeMoment scrubStepped = ChromeMoment('scrubStepped');

  /// A speed slider moved by one step.
  static const ChromeMoment speedStepped = ChromeMoment('speedStepped');

  /// A speed slider landed on a marked speed. Raised beside [speedStepped],
  /// not in its place.
  static const ChromeMoment speedMarkReached = ChromeMoment('speedMarkReached');

  /// Playback was started or paused by the user.
  static const ChromeMoment playbackToggled = ChromeMoment('playbackToggled');

  /// A voice message, a round video or a track played to its end.
  static const ChromeMoment playbackEnded = ChromeMoment('playbackEnded');

  /// The user went to the next or the previous item of the queue.
  static const ChromeMoment trackSkipped = ChromeMoment('trackSkipped');

  /// The speed button went to its next speed.
  static const ChromeMoment speedTapped = ChromeMoment('speedTapped');

  /// A waveform was dragged or tapped to seek.
  static const ChromeMoment waveformSeeked = ChromeMoment('waveformSeeked');

  /// A transcript was asked for by a user who may not have one.
  static const ChromeMoment transcriptRefused = ChromeMoment(
    'transcriptRefused',
  );

  /// A transcript was asked for with no trial left.
  static const ChromeMoment transcriptTrialsEnded = ChromeMoment(
    'transcriptTrialsEnded',
  );

  // --- Lists, menus and previews ---

  /// A long press selected a row of a list.
  static const ChromeMoment rowHeld = ChromeMoment('rowHeld');

  /// A long press lifted a row or a tab to be moved.
  static const ChromeMoment rowLifted = ChromeMoment('rowLifted');

  /// A long press on a reaction chip was accepted.
  static const ChromeMoment reactionHeld = ChromeMoment('reactionHeld');

  /// A long press opened a menu.
  static const ChromeMoment menuHeld = ChromeMoment('menuHeld');

  /// A long press on a message was accepted: it is selected, or a sweep of
  /// the selection starts.
  static const ChromeMoment messageHeld = ChromeMoment('messageHeld');

  /// A row swiped aside crossed the point past which its release acts,
  /// either way.
  static const ChromeMoment swipeArmed = ChromeMoment('swipeArmed');

  /// A list pulled past its start crossed the point past which its release
  /// acts, either way.
  static const ChromeMoment pullArmed = ChromeMoment('pullArmed');

  /// A held press opened a preview.
  static const ChromeMoment peekOpened = ChromeMoment('peekOpened');

  /// The finger of an open preview moved on to another item.
  static const ChromeMoment peekSwapped = ChromeMoment('peekSwapped');

  /// An open preview showed its menu.
  static const ChromeMoment peekMenuShown = ChromeMoment('peekMenuShown');

  /// A preview grew into the screen it shows.
  static const ChromeMoment peekExpanded = ChromeMoment('peekExpanded');

  /// The reaction strip was pulled past the point where its release opens
  /// the whole picker, or back.
  static const ChromeMoment reactionStripTurned = ChromeMoment(
    'reactionStripTurned',
  );

  /// The thumb of a fast scrollbar was grabbed.
  static const ChromeMoment scrollbarGrabbed = ChromeMoment('scrollbarGrabbed');

  /// The label of a dragged fast scrollbar changed.
  static const ChromeMoment scrollbarLabelChanged = ChromeMoment(
    'scrollbarLabelChanged',
  );

  // --- Composer, panel and attach sheet ---

  /// A long press selected a word of an input.
  static const ChromeMoment textHeld = ChromeMoment('textHeld');

  /// A dragged selection handle of an input moved the selection.
  static const ChromeMoment textHandleMoved = ChromeMoment('textHandleMoved');

  /// The options of a draft's reply, edit or link opened.
  static const ChromeMoment draftOptionsOpened = ChromeMoment(
    'draftOptionsOpened',
  );

  /// A long press opened an emoji's tone picker.
  static const ChromeMoment tonePickerOpened = ChromeMoment('tonePickerOpened');

  /// The finger over a tone picker moved to another tone.
  static const ChromeMoment toneHovered = ChromeMoment('toneHovered');

  /// A tone was chosen.
  static const ChromeMoment toneChosen = ChromeMoment('toneChosen');

  /// A send was refused for a limit, told lightly.
  static const ChromeMoment limitNudged = ChromeMoment('limitNudged');

  /// A send was refused for a limit, told as an error.
  static const ChromeMoment limitRefused = ChromeMoment('limitRefused');

  /// Every stock moment.
  static const List<ChromeMoment> values = [
    messageSent,
    messageReceived,
    noticeArrived,
    recordStarted,
    recordRaised,
    recordSent,
    recordStopped,
    recordCancelled,
    recordTooShort,
    recordLocked,
    recordKindSwitched,
    recordRefused,
    recordCancelArmed,
    recordPaused,
    recordResumed,
    recordPreviewDeleted,
    trimHandleGrabbed,
    roundSeamCrossed,
    chapterCrossed,
    scrubStepped,
    speedStepped,
    speedMarkReached,
    playbackToggled,
    playbackEnded,
    trackSkipped,
    speedTapped,
    waveformSeeked,
    transcriptRefused,
    transcriptTrialsEnded,
    rowHeld,
    rowLifted,
    reactionHeld,
    menuHeld,
    messageHeld,
    swipeArmed,
    pullArmed,
    peekOpened,
    peekSwapped,
    peekMenuShown,
    peekExpanded,
    reactionStripTurned,
    scrollbarGrabbed,
    scrollbarLabelChanged,
    textHeld,
    textHandleMoved,
    draftOptionsOpened,
    tonePickerOpened,
    toneHovered,
    toneChosen,
    limitNudged,
    limitRefused,
  ];
}
