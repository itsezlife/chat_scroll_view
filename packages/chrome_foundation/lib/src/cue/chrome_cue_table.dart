import 'package:chrome_foundation/src/cue/chrome_cue.dart';
import 'package:chrome_foundation/src/cue/chrome_moment.dart';
import 'package:chrome_foundation/src/motion/chrome_cue_timing.dart';
import 'package:flutter/foundation.dart';

/// Moment by moment, what is felt and heard: the pure half of the cue door.
///
/// The presets are [android], [iOS] and [desktop], and [forPlatform] picks
/// one. A host changes a row with [withRow], several with [withRows], or
/// writes a table of its own. A moment with no row plays nothing.
@immutable
final class ChromeCueTable {
  /// A table of exactly these rows.
  const ChromeCueTable(Map<ChromeMoment, ChromeCue> rows) : _rows = rows;

  /// The preset for [platform]. In a browser ([web]) the interface feels as
  /// on the system the browser runs on, recording and playback have no
  /// haptics, and only a sent message and a notice sound.
  factory ChromeCueTable.forPlatform(
    TargetPlatform platform, {
    bool web = kIsWeb,
  }) => switch (platform) {
    TargetPlatform.android ||
    TargetPlatform.fuchsia => web ? _androidWeb : android,
    TargetPlatform.iOS => web ? _iOSWeb : iOS,
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => web ? _desktopWeb : desktop,
  };

  /// Android: a key tap at the steps of a recording, a tick on a seek's
  /// chapters and a slider's steps, both message sounds.
  static const ChromeCueTable android = ChromeCueTable({
    // Messages, recording, playback.
    ChromeMoment.messageSent: ChromeCue(
      sound: ChromeSoundSlot.sent,
      soundGap: ChromeCueTiming.sentGap,
      soundsWhileRecording: false,
    ),
    ChromeMoment.messageReceived: ChromeCue(
      sound: ChromeSoundSlot.received,
      soundGap: ChromeCueTiming.receivedGap,
      soundsWhileRecording: false,
    ),
    ChromeMoment.noticeArrived: ChromeCue(
      haptic: ChromeHapticKind.notification,
      sound: ChromeSoundSlot.notice,
    ),
    ChromeMoment.recordStarted: _medium,
    ChromeMoment.recordRaised: _none,
    ChromeMoment.recordSent: _medium,
    ChromeMoment.recordStopped: _medium,
    ChromeMoment.recordCancelled: _medium,
    ChromeMoment.recordTooShort: _medium,
    ChromeMoment.recordLocked: _medium,
    ChromeMoment.recordKindSwitched: _medium,
    ChromeMoment.recordRefused: _medium,
    ChromeMoment.recordCancelArmed: _none,
    ChromeMoment.recordPaused: _none,
    ChromeMoment.recordResumed: _none,
    ChromeMoment.recordPreviewDeleted: _medium,
    ChromeMoment.trimHandleGrabbed: _medium,
    ChromeMoment.roundSeamCrossed: _medium,
    ChromeMoment.chapterCrossed: _selection,
    ChromeMoment.scrubStepped: _none,
    ChromeMoment.speedStepped: _selection,
    ChromeMoment.speedMarkReached: _none,
    ChromeMoment.playbackToggled: _none,
    ChromeMoment.playbackEnded: _none,
    ChromeMoment.trackSkipped: _none,
    ChromeMoment.speedTapped: _none,
    ChromeMoment.waveformSeeked: _none,
    ChromeMoment.transcriptRefused: _medium,
    ChromeMoment.transcriptTrialsEnded: _error,
    // Lists, menus, previews, inputs.
    ChromeMoment.rowHeld: _hold,
    ChromeMoment.rowLifted: _hold,
    ChromeMoment.reactionHeld: _hold,
    ChromeMoment.menuHeld: _hold,
    ChromeMoment.messageHeld: _hold,
    ChromeMoment.swipeArmed: _medium,
    ChromeMoment.pullArmed: _medium,
    ChromeMoment.peekOpened: _hold,
    ChromeMoment.peekSwapped: _selection,
    ChromeMoment.peekMenuShown: _hold,
    ChromeMoment.peekExpanded: _selection,
    ChromeMoment.reactionStripTurned: _selection,
    ChromeMoment.scrollbarGrabbed: _medium,
    ChromeMoment.scrollbarLabelChanged: _selection,
    ChromeMoment.textHeld: _hold,
    ChromeMoment.textHandleMoved: _selection,
    ChromeMoment.draftOptionsOpened: _medium,
    ChromeMoment.tonePickerOpened: _hold,
    ChromeMoment.toneHovered: _selection,
    ChromeMoment.toneChosen: _medium,
    ChromeMoment.limitNudged: _selection,
    ChromeMoment.limitRefused: _heavy,
  });

  /// iOS: a light impact as a recording starts, the error pattern when it is
  /// refused or too short, the sent sound. A message that arrives in the open
  /// chat has the notice's own.
  static const ChromeCueTable iOS = ChromeCueTable({
    // Messages, recording, playback.
    ChromeMoment.messageSent: ChromeCue(sound: ChromeSoundSlot.sent),
    ChromeMoment.messageReceived: ChromeCue(sound: ChromeSoundSlot.notice),
    ChromeMoment.noticeArrived: ChromeCue(
      haptic: ChromeHapticKind.notification,
      sound: ChromeSoundSlot.notice,
    ),
    ChromeMoment.recordStarted: _light,
    ChromeMoment.recordRaised: ChromeCue(sound: ChromeSoundSlot.recordStart),
    ChromeMoment.recordSent: _selection,
    ChromeMoment.recordStopped: _none,
    ChromeMoment.recordCancelled: _none,
    ChromeMoment.recordTooShort: _error,
    ChromeMoment.recordLocked: _none,
    ChromeMoment.recordKindSwitched: _medium,
    ChromeMoment.recordRefused: _error,
    ChromeMoment.recordCancelArmed: _none,
    ChromeMoment.recordPaused: _none,
    ChromeMoment.recordResumed: _none,
    ChromeMoment.recordPreviewDeleted: _none,
    ChromeMoment.trimHandleGrabbed: _none,
    ChromeMoment.roundSeamCrossed: _light,
    ChromeMoment.chapterCrossed: _light,
    ChromeMoment.scrubStepped: _medium,
    ChromeMoment.speedStepped: _none,
    ChromeMoment.speedMarkReached: _soft,
    ChromeMoment.playbackToggled: _none,
    ChromeMoment.playbackEnded: _none,
    ChromeMoment.trackSkipped: _none,
    ChromeMoment.speedTapped: _none,
    ChromeMoment.waveformSeeked: _none,
    ChromeMoment.transcriptRefused: _medium,
    ChromeMoment.transcriptTrialsEnded: _medium,
    // Lists, menus, previews, inputs.
    ChromeMoment.rowHeld: _medium,
    ChromeMoment.rowLifted: _medium,
    ChromeMoment.reactionHeld: _medium,
    ChromeMoment.menuHeld: _medium,
    ChromeMoment.messageHeld: _hold,
    ChromeMoment.swipeArmed: _medium,
    ChromeMoment.pullArmed: _medium,
    ChromeMoment.peekOpened: _medium,
    ChromeMoment.peekSwapped: _selection,
    ChromeMoment.peekMenuShown: _hold,
    ChromeMoment.peekExpanded: _selection,
    ChromeMoment.reactionStripTurned: _selection,
    ChromeMoment.scrollbarGrabbed: _medium,
    ChromeMoment.scrollbarLabelChanged: _selection,
    ChromeMoment.textHeld: ChromeCue(
      haptic: ChromeHapticKind.heavy,
      sound: ChromeSoundSlot.systemClick,
    ),
    ChromeMoment.textHandleMoved: _none,
    ChromeMoment.draftOptionsOpened: _medium,
    ChromeMoment.tonePickerOpened: _hold,
    ChromeMoment.toneHovered: _selection,
    ChromeMoment.toneChosen: _medium,
    ChromeMoment.limitNudged: _selection,
    ChromeMoment.limitRefused: _heavy,
  });

  /// Desktop: nothing is felt and nothing is heard. Every stock moment has
  /// its row, for a host to replace.
  static const ChromeCueTable desktop = ChromeCueTable({
    // Messages, recording, playback.
    ChromeMoment.messageSent: _none,
    ChromeMoment.messageReceived: _none,
    ChromeMoment.noticeArrived: ChromeCue(sound: ChromeSoundSlot.notice),
    ChromeMoment.recordStarted: _none,
    ChromeMoment.recordRaised: _none,
    ChromeMoment.recordSent: _none,
    ChromeMoment.recordStopped: _none,
    ChromeMoment.recordCancelled: _none,
    ChromeMoment.recordTooShort: _none,
    ChromeMoment.recordLocked: _none,
    ChromeMoment.recordKindSwitched: _none,
    ChromeMoment.recordRefused: _none,
    ChromeMoment.recordCancelArmed: _none,
    ChromeMoment.recordPaused: _none,
    ChromeMoment.recordResumed: _none,
    ChromeMoment.recordPreviewDeleted: _none,
    ChromeMoment.trimHandleGrabbed: _none,
    ChromeMoment.roundSeamCrossed: _none,
    ChromeMoment.chapterCrossed: _none,
    ChromeMoment.scrubStepped: _none,
    ChromeMoment.speedStepped: _none,
    ChromeMoment.speedMarkReached: _none,
    ChromeMoment.playbackToggled: _none,
    ChromeMoment.playbackEnded: _none,
    ChromeMoment.trackSkipped: _none,
    ChromeMoment.speedTapped: _none,
    ChromeMoment.waveformSeeked: _none,
    ChromeMoment.transcriptRefused: _none,
    ChromeMoment.transcriptTrialsEnded: _none,
    // Lists, menus, previews, inputs.
    ChromeMoment.rowHeld: _none,
    ChromeMoment.rowLifted: _none,
    ChromeMoment.reactionHeld: _none,
    ChromeMoment.menuHeld: _none,
    ChromeMoment.messageHeld: _none,
    ChromeMoment.swipeArmed: _none,
    ChromeMoment.pullArmed: _none,
    ChromeMoment.peekOpened: _none,
    ChromeMoment.peekSwapped: _none,
    ChromeMoment.peekMenuShown: _none,
    ChromeMoment.peekExpanded: _none,
    ChromeMoment.reactionStripTurned: _none,
    ChromeMoment.scrollbarGrabbed: _none,
    ChromeMoment.scrollbarLabelChanged: _none,
    ChromeMoment.textHeld: _none,
    ChromeMoment.textHandleMoved: _none,
    ChromeMoment.draftOptionsOpened: _none,
    ChromeMoment.tonePickerOpened: _none,
    ChromeMoment.toneHovered: _none,
    ChromeMoment.toneChosen: _none,
    ChromeMoment.limitNudged: _none,
    ChromeMoment.limitRefused: _none,
  });

  static final ChromeCueTable _androidWeb = android.withRows(_webAudio);
  static final ChromeCueTable _iOSWeb = iOS.withRows(_webAudio);
  static final ChromeCueTable _desktopWeb = desktop.withRows(_webAudio);

  // A browser's rows, over those of the system it runs on.
  static const Map<ChromeMoment, ChromeCue> _webAudio = {
    ChromeMoment.messageSent: ChromeCue(
      sound: ChromeSoundSlot.sent,
      volume: 0.2,
      soundGap: ChromeCueTiming.sentGapWeb,
    ),
    ChromeMoment.messageReceived: _none,
    ChromeMoment.noticeArrived: ChromeCue(
      haptic: ChromeHapticKind.notification,
      sound: ChromeSoundSlot.notice,
      volume: 0.5,
    ),
    ChromeMoment.recordStarted: _none,
    ChromeMoment.recordRaised: _none,
    ChromeMoment.recordSent: _none,
    ChromeMoment.recordStopped: _none,
    ChromeMoment.recordCancelled: _none,
    ChromeMoment.recordTooShort: _none,
    ChromeMoment.recordLocked: _none,
    ChromeMoment.recordKindSwitched: _none,
    ChromeMoment.recordRefused: _none,
    ChromeMoment.recordCancelArmed: _none,
    ChromeMoment.recordPaused: _none,
    ChromeMoment.recordResumed: _none,
    ChromeMoment.recordPreviewDeleted: _none,
    ChromeMoment.trimHandleGrabbed: _none,
    ChromeMoment.roundSeamCrossed: _none,
    ChromeMoment.chapterCrossed: _none,
    ChromeMoment.scrubStepped: _none,
    ChromeMoment.speedStepped: _none,
    ChromeMoment.speedMarkReached: _none,
    ChromeMoment.playbackToggled: _none,
    ChromeMoment.playbackEnded: _none,
    ChromeMoment.trackSkipped: _none,
    ChromeMoment.speedTapped: _none,
    ChromeMoment.waveformSeeked: _none,
    ChromeMoment.transcriptRefused: _none,
    ChromeMoment.transcriptTrialsEnded: _none,
  };

  final Map<ChromeMoment, ChromeCue> _rows;

  /// The cue of [moment]; [ChromeCue.none] when it has no row.
  ChromeCue operator [](ChromeMoment moment) => _rows[moment] ?? ChromeCue.none;

  /// The moments with a row.
  Iterable<ChromeMoment> get moments => _rows.keys;

  /// This table with [cue] as the row of [moment].
  ChromeCueTable withRow(ChromeMoment moment, ChromeCue cue) =>
      withRows({moment: cue});

  /// This table with [rows] over its own.
  ChromeCueTable withRows(Map<ChromeMoment, ChromeCue> rows) =>
      ChromeCueTable(Map.unmodifiable({..._rows, ...rows}));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChromeCueTable && mapEquals(other._rows, _rows);

  @override
  int get hashCode => Object.hashAllUnordered([
    for (final MapEntry(:key, :value) in _rows.entries) Object.hash(key, value),
  ]);

  static const ChromeCue _none = ChromeCue.none;
  static const ChromeCue _selection = ChromeCue(
    haptic: ChromeHapticKind.selection,
  );
  static const ChromeCue _light = ChromeCue(haptic: ChromeHapticKind.light);
  static const ChromeCue _medium = ChromeCue(haptic: ChromeHapticKind.medium);
  static const ChromeCue _heavy = ChromeCue(haptic: ChromeHapticKind.heavy);
  static const ChromeCue _soft = ChromeCue(haptic: ChromeHapticKind.soft);
  static const ChromeCue _error = ChromeCue(haptic: ChromeHapticKind.error);
  static const ChromeCue _hold = ChromeCue(haptic: ChromeHapticKind.longPress);
}
