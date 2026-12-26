/// The cue door's table: every moment on every platform, as one table.
///
/// **Seam:** `ChromeCueTable`, its presets and its copies. The rows are
/// written out here by hand, so a changed cell fails with its row's name.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Row = (
  String rows,
  ChromeMoment moment,
  ChromeCue android,
  ChromeCue iOS,
  ChromeCue desktop,
  ChromeCue web,
);

const ChromeCue _none = ChromeCue.none;
const ChromeCue _selection = ChromeCue(haptic: ChromeHapticKind.selection);
const ChromeCue _light = ChromeCue(haptic: ChromeHapticKind.light);
const ChromeCue _medium = ChromeCue(haptic: ChromeHapticKind.medium);
const ChromeCue _heavy = ChromeCue(haptic: ChromeHapticKind.heavy);
const ChromeCue _soft = ChromeCue(haptic: ChromeHapticKind.soft);
const ChromeCue _error = ChromeCue(haptic: ChromeHapticKind.error);
const ChromeCue _hold = ChromeCue(haptic: ChromeHapticKind.longPress);

/// The moments of messages, recording and playback. The web column is a
/// browser's on any system.
const List<_Row> _audio = [
  (
    'V-45 S-01 A-23',
    ChromeMoment.messageSent,
    ChromeCue(
      sound: ChromeSoundSlot.sent,
      soundGap: Duration(milliseconds: 100),
      soundsWhileRecording: false,
    ),
    ChromeCue(sound: ChromeSoundSlot.sent),
    _none,
    ChromeCue(
      sound: ChromeSoundSlot.sent,
      volume: 0.2,
      soundGap: Duration(milliseconds: 300),
    ),
  ),
  (
    'V-45 S-02 N-02 A-23',
    ChromeMoment.messageReceived,
    ChromeCue(
      sound: ChromeSoundSlot.received,
      soundGap: Duration(milliseconds: 500),
      soundsWhileRecording: false,
    ),
    ChromeCue(sound: ChromeSoundSlot.notice),
    _none,
    _none,
  ),
  (
    'V-48 N-01 N-07',
    ChromeMoment.noticeArrived,
    ChromeCue(
      haptic: ChromeHapticKind.notification,
      sound: ChromeSoundSlot.notice,
    ),
    ChromeCue(
      haptic: ChromeHapticKind.notification,
      sound: ChromeSoundSlot.notice,
    ),
    ChromeCue(sound: ChromeSoundSlot.notice),
    ChromeCue(
      haptic: ChromeHapticKind.notification,
      sound: ChromeSoundSlot.notice,
      volume: 0.5,
    ),
  ),
  ('V-47 S-11', ChromeMoment.recordStarted, _medium, _light, _none, _none),
  (
    'S-05',
    ChromeMoment.recordRaised,
    _none,
    ChromeCue(sound: ChromeSoundSlot.recordStart),
    _none,
    _none,
  ),
  ('V-47 S-12', ChromeMoment.recordSent, _medium, _selection, _none, _none),
  ('V-47 S-12 S-06', ChromeMoment.recordStopped, _medium, _none, _none, _none),
  (
    'V-47 S-12 S-06',
    ChromeMoment.recordCancelled,
    _medium,
    _none,
    _none,
    _none,
  ),
  ('V-47 S-12', ChromeMoment.recordTooShort, _medium, _error, _none, _none),
  ('V-47 S-13 S-06', ChromeMoment.recordLocked, _medium, _none, _none, _none),
  (
    'V-47 S-14',
    ChromeMoment.recordKindSwitched,
    _medium,
    _medium,
    _none,
    _none,
  ),
  ('V-47 S-15', ChromeMoment.recordRefused, _medium, _error, _none, _none),
  ('S-16', ChromeMoment.recordCancelArmed, _none, _none, _none, _none),
  ('S-16 S-06', ChromeMoment.recordPaused, _none, _none, _none, _none),
  ('S-16', ChromeMoment.recordResumed, _none, _none, _none, _none),
  (
    'V-47 S-16',
    ChromeMoment.recordPreviewDeleted,
    _medium,
    _none,
    _none,
    _none,
  ),
  ('V-47 S-16', ChromeMoment.trimHandleGrabbed, _medium, _none, _none, _none),
  ('V-47 S-17', ChromeMoment.roundSeamCrossed, _medium, _light, _none, _none),
  ('V-47 S-18', ChromeMoment.chapterCrossed, _selection, _light, _none, _none),
  ('V-47 S-18', ChromeMoment.scrubStepped, _none, _medium, _none, _none),
  ('V-47 S-19', ChromeMoment.speedStepped, _selection, _none, _none, _none),
  ('V-47 S-19', ChromeMoment.speedMarkReached, _none, _soft, _none, _none),
  ('S-07 S-20', ChromeMoment.playbackToggled, _none, _none, _none, _none),
  ('S-07', ChromeMoment.playbackEnded, _none, _none, _none, _none),
  ('S-20', ChromeMoment.trackSkipped, _none, _none, _none, _none),
  ('S-20', ChromeMoment.speedTapped, _none, _none, _none, _none),
  ('S-20', ChromeMoment.waveformSeeked, _none, _none, _none, _none),
  ('S-21', ChromeMoment.transcriptRefused, _medium, _medium, _none, _none),
  ('S-21', ChromeMoment.transcriptTrialsEnded, _error, _medium, _none, _none),
];

/// The interface's moments: what the chrome played before it had a door. A
/// browser has the column of the system it runs on.
const List<(ChromeMoment, ChromeCue android, ChromeCue iOS)> _interface = [
  (ChromeMoment.rowHeld, _hold, _medium),
  (ChromeMoment.rowLifted, _hold, _medium),
  (ChromeMoment.reactionHeld, _hold, _medium),
  (ChromeMoment.menuHeld, _hold, _medium),
  (ChromeMoment.messageHeld, _hold, _hold),
  (ChromeMoment.swipeArmed, _medium, _medium),
  (ChromeMoment.pullArmed, _medium, _medium),
  (ChromeMoment.peekOpened, _hold, _medium),
  (ChromeMoment.peekSwapped, _selection, _selection),
  (ChromeMoment.peekMenuShown, _hold, _hold),
  (ChromeMoment.peekExpanded, _selection, _selection),
  (ChromeMoment.reactionStripTurned, _selection, _selection),
  (ChromeMoment.scrollbarGrabbed, _medium, _medium),
  (ChromeMoment.scrollbarLabelChanged, _selection, _selection),
  (
    ChromeMoment.textHeld,
    _hold,
    ChromeCue(
      haptic: ChromeHapticKind.heavy,
      sound: ChromeSoundSlot.systemClick,
    ),
  ),
  (ChromeMoment.textHandleMoved, _selection, _none),
  (ChromeMoment.draftOptionsOpened, _medium, _medium),
  (ChromeMoment.tonePickerOpened, _hold, _hold),
  (ChromeMoment.toneHovered, _selection, _selection),
  (ChromeMoment.toneChosen, _medium, _medium),
  (ChromeMoment.limitNudged, _selection, _selection),
  (ChromeMoment.limitRefused, _heavy, _heavy),
];

ChromeCueTable _table(TargetPlatform platform, {bool web = false}) =>
    ChromeCueTable.forPlatform(platform, web: web);

void main() {
  for (final (rows, moment, android, iOS, desktop, web) in _audio) {
    test('$rows: $moment', () {
      for (final platform in TargetPlatform.values) {
        final expected = switch (platform) {
          TargetPlatform.android || TargetPlatform.fuchsia => android,
          TargetPlatform.iOS => iOS,
          _ => desktop,
        };
        expect(_table(platform)[moment], expected, reason: platform.name);
        expect(
          _table(platform, web: true)[moment],
          web,
          reason: '${platform.name}, in a browser',
        );
      }
    });
  }

  for (final (moment, android, iOS) in _interface) {
    test('interface: $moment', () {
      for (final platform in TargetPlatform.values) {
        final expected = switch (platform) {
          TargetPlatform.android || TargetPlatform.fuchsia => android,
          TargetPlatform.iOS => iOS,
          _ => _none,
        };
        for (final web in [false, true]) {
          expect(
            _table(platform, web: web)[moment],
            expected,
            reason: '${platform.name}, web: $web',
          );
        }
      }
    });
  }

  test('every stock moment is in the table above once, and every preset has '
      'a row for it', () {
    final written = [
      for (final row in _audio) row.$2,
      for (final row in _interface) row.$1,
    ];
    expect(written.toSet(), hasLength(written.length));
    expect(written, unorderedEquals(ChromeMoment.values));
    for (final platform in TargetPlatform.values) {
      for (final web in [false, true]) {
        expect(
          _table(platform, web: web).moments,
          containsAll(ChromeMoment.values),
        );
      }
    }
  });

  test('S-22: the haptic kinds are a closed set of eleven', () {
    expect(ChromeHapticKind.values.map((kind) => kind.name), [
      'selection',
      'light',
      'medium',
      'heavy',
      'soft',
      'rigid',
      'success',
      'warning',
      'error',
      'notification',
      'longPress',
    ]);
  });

  group('a host', () {
    const bell = ChromeSoundSlot('bell');
    const doorbell = ChromeMoment('doorbell');

    test('replaces a row and keeps the others', () {
      final table = ChromeCueTable.android.withRow(
        ChromeMoment.messageSent,
        const ChromeCue(haptic: ChromeHapticKind.success, sound: bell),
      );
      expect(table[ChromeMoment.messageSent].sound, bell);
      expect(
        table[ChromeMoment.recordLocked],
        ChromeCueTable.android[ChromeMoment.recordLocked],
      );
    });

    test('copies a row with changes, a haptic or a sound taken out of it', () {
      final sent = ChromeCueTable.android[ChromeMoment.messageSent];
      final felt = sent.copyWith(haptic: () => ChromeHapticKind.light);
      expect(felt.haptic, ChromeHapticKind.light);
      expect(felt.sound, ChromeSoundSlot.sent);
      expect(felt.soundGap, sent.soundGap);
      expect(felt.copyWith(sound: () => null).sound, isNull);
    });

    test('adds a moment of its own; one no table has plays nothing', () {
      expect(ChromeCueTable.iOS[doorbell], ChromeCue.none);
      final table = ChromeCueTable.iOS.withRow(
        doorbell,
        const ChromeCue(sound: bell),
      );
      expect(table[doorbell].sound, bell);
    });

    test('writes the whole table', () {
      const table = ChromeCueTable({
        ChromeMoment.rowHeld: ChromeCue(haptic: ChromeHapticKind.rigid),
      });
      expect(table[ChromeMoment.rowHeld].haptic, ChromeHapticKind.rigid);
      expect(table[ChromeMoment.messageSent], ChromeCue.none);
    });
  });
}
