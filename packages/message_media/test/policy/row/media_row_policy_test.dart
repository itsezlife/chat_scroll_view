import 'dart:ui' show Size;

import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeInputClass, ChromeWidthClass;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show MediaStatus, MediaStatusIcon;

/// The presets in the order of the table's columns.
const _presets = {
  'android': MediaRowPolicy.android(),
  'ios': MediaRowPolicy.ios(),
  'desktop': MediaRowPolicy.desktop(),
  'web': MediaRowPolicy.web(),
};

const _length = Duration(minutes: 3, seconds: 7);
const _idle = MediaPlaybackState.idle();
const _playing = MediaPlaybackState.active(
  MediaPlaybackPhase.playing,
  position: Duration(seconds: 65),
);
const _paused = MediaPlaybackState.active(
  MediaPlaybackPhase.paused,
  position: Duration(seconds: 65),
);

/// Holds one row of the table: [read] of each preset is the value of its
/// column.
void _row<T>(
  String name,
  T Function(MediaRowPolicy policy) read, {
  required T android,
  required T ios,
  required T desktop,
  required T web,
}) => test(name, () {
  expect(
    {for (final MapEntry(:key, :value) in _presets.entries) key: read(value)},
    {'android': android, 'ios': ios, 'desktop': desktop, 'web': web},
  );
});

void main() {
  group('voice row', () {
    _row(
      'V-21, P-03: needs the whole file',
      (policy) => policy.needsWholeFile(MediaItemKind.voice),
      android: true,
      ios: true,
      desktop: false,
      web: true,
    );
    _row(
      'V-21, P-04: a file that is not here offers download or play',
      (policy) => policy
          .controlOf(
            MediaItemKind.voice,
            const MediaStatus.icon(MediaStatusIcon.download),
            _idle,
          )
          .icon,
      android: MediaStatusIcon.download,
      ios: MediaStatusIcon.download,
      desktop: MediaStatusIcon.play,
      web: MediaStatusIcon.download,
    );
    _row(
      'V-42, P-49: the clock at rest',
      (policy) => policy.voice.clock.textOf(_idle, total: _length),
      android: '03:07',
      ios: '3:07',
      desktop: '3:07',
      web: '3:07',
    );
    _row(
      'V-42, P-49: the clock while playing',
      (policy) => policy.voice.clock.textOf(_playing, total: _length),
      android: '01:05',
      ios: '2:02',
      desktop: '1:05 / 3:07',
      web: '1:05 / 3:07',
    );
    _row(
      'V-42, P-49: the clock from an hour on',
      (policy) => policy.voice.clock.textOf(
        _idle,
        total: const Duration(hours: 1, minutes: 2, seconds: 3),
      ),
      android: '1:02:03',
      ios: '1:02:03',
      desktop: '1:02:03',
      web: '1:02:03',
    );
    _row(
      'V-42, P-49: how often the clock is told anew',
      (policy) => policy.voice.clock.refresh.inMilliseconds,
      android: 0,
      ios: 500,
      desktop: 0,
      web: 0,
    );
    _row(
      'V-42, P-49: the bytes take the clock while downloading',
      (policy) => policy.voice.clock.showsTransfer,
      android: false,
      ios: false,
      desktop: true,
      web: false,
    );
    _row(
      'V-42, P-50: bars, gap and heights',
      (policy) => switch (policy.voice.bars) {
        final bars => (bars.width, bars.gap, bars.minHeight, bars.maxHeight),
      },
      android: (2.0, 1.0, 2.0, 16.0),
      ios: (2.0, 2.0, 2.0, 18.0),
      desktop: (2.0, 1.0, 3.0, 17.0),
      web: (2.0, 2.0, 4.0, 23.0),
    );
    _row(
      'V-42, P-50: which peak a bar shows, and how it is scaled and stands',
      (policy) => switch (policy.voice.bars) {
        final bars => (bars.pick, bars.scale, bars.standsOnBase),
      },
      android: (MediaWaveformPick.first, MediaWaveformScale.full, false),
      ios: (MediaWaveformPick.loudest, MediaWaveformScale.loudestOfItem, true),
      desktop: (
        MediaWaveformPick.loudestCarried,
        MediaWaveformScale.loudestOfItem,
        false,
      ),
      web: (
        MediaWaveformPick.loudestCarried,
        MediaWaveformScale.loudestOfItem,
        true,
      ),
    );
    _row(
      'V-42, P-50: how many bars 400 holds',
      (policy) => policy.voice.bars.countIn(400),
      android: 133,
      ios: 100,
      desktop: 100,
      web: 100,
    );
    _row(
      "V-42, P-50: the waveform's own width in a wide window",
      (policy) => policy.voice.bars.extentIn(ChromeWidthClass.expanded),
      android: null,
      ios: null,
      desktop: null,
      web: (min: 190.0, max: 256.0),
    );
    _row(
      "V-42, P-50: the waveform's own width in a compact window",
      (policy) => policy.voice.bars.extentIn(ChromeWidthClass.compact),
      android: null,
      ios: null,
      desktop: null,
      web: (min: 152.0, max: 190.0),
    );
    _row(
      'V-42, P-51: what the level behind the control follows',
      (policy) => policy.voice.level,
      android: const MediaRowLevel(
        MediaLevelSource.spectrum,
        delay: Duration(milliseconds: 130),
      ),
      ios: const MediaRowLevel(MediaLevelSource.peak),
      desktop: const MediaRowLevel(MediaLevelSource.waveform),
      web: const MediaRowLevel(MediaLevelSource.none),
    );

    for (final (input, idle, playing, paused) in [
      (
        ChromeInputClass.mouse,
        [true, false, false, true],
        [true, true, true, true],
        [true, true, true, true],
      ),
      (
        ChromeInputClass.touch,
        [true, false, false, false],
        [true, true, true, true],
        [true, true, true, false],
      ),
    ]) {
      for (final (name, state, columns) in [
        ('idle', _idle, idle),
        ('playing', _playing, playing),
        ('paused', _paused, paused),
      ]) {
        _row(
          'V-29, P-25: a seek by ${input.name} while $name',
          (policy) => policy.voice.seekBy(input).allows(state),
          android: columns[0],
          ios: columns[1],
          desktop: columns[2],
          web: columns[3],
        );
      }
    }
    _row(
      'V-29, P-25: a tap, a drag, and whether the player follows it, by mouse',
      (policy) => switch (policy.voice.seekBy(ChromeInputClass.mouse)) {
        final seek => (seek.taps, seek.drags, seek.live),
      },
      android: (false, true, false),
      ios: (false, true, false),
      desktop: (true, true, false),
      web: (true, true, true),
    );
    _row(
      'V-29, P-25: the same by touch',
      (policy) => switch (policy.voice.seekBy(ChromeInputClass.touch)) {
        final seek => (seek.taps, seek.drags, seek.live),
      },
      android: (false, true, false),
      ios: (false, true, false),
      desktop: (true, true, false),
      web: (true, true, false),
    );
    _row(
      'V-29, P-26: the sound stops while held, the time shows on hover',
      (policy) => (policy.voice.seek.pauses, policy.voice.seek.hoverTime),
      android: (false, false),
      ios: (false, false),
      desktop: (true, true),
      web: (true, false),
    );
    _row(
      'V-29, P-26: where a drag takes the position, and after how far',
      (policy) => (policy.voice.seek.grip, policy.voice.seek.slop),
      android: (MediaSeekGrip.fromPress, 12.6),
      ios: (MediaSeekGrip.fromTaken, null),
      desktop: (MediaSeekGrip.pointer, null),
      web: (MediaSeekGrip.pointer, null),
    );
    _row(
      "V-29, P-26: a mouse's press holds, the clock follows, it plays after",
      (policy) => switch (policy.voice.seek) {
        final seek => (seek.holdsAtPress, seek.movesClock, seek.playsAfter),
      },
      android: (false, false, false),
      ios: (false, false, false),
      desktop: (true, true, true),
      web: (true, false, true),
    );
    _row(
      'V-29: an item heard once is never moved',
      (policy) =>
          policy.voice.seek.allows(_playing, lifetime: MediaLifetime.once),
      android: false,
      ios: false,
      desktop: false,
      web: false,
    );
    _row(
      'V-26, P-23: the speed button is not on the row',
      (policy) => policy.voice.speed.onRow,
      android: false,
      ios: false,
      desktop: false,
      web: false,
    );
    _row(
      'V-26, P-19: the speeds a tap goes through from 1',
      (policy) {
        final speeds = <double?>[];
        double? speed = 1;
        for (var tap = 0; tap < 3 && speed != null; tap++) {
          speed = policy.voice.speed.next(speed);
          speeds.add(speed);
        }
        return speeds.join(', ');
      },
      android: '1.5, 2.0, 1.0',
      ios: '1.5, 2.0, 1.0',
      desktop: '1.7, 1.0, 1.7',
      web: 'null',
    );
    _row(
      'V-26, P-19: a tap from a speed outside the cycle',
      (policy) => policy.voice.speed.next(0.5),
      android: 1,
      ios: 1,
      desktop: 1,
      web: null,
    );
    _row(
      'V-26, P-20: what opens the menu, and whether a change is told (P-24)',
      (policy) => (policy.voice.speed.menu, policy.voice.speed.tells),
      android: (MediaSpeedMenuTrigger.longPress, true),
      ios: (MediaSpeedMenuTrigger.longPress, true),
      desktop: (MediaSpeedMenuTrigger.hover, false),
      web: (MediaSpeedMenuTrigger.none, false),
    );
    test('V-26, P-19: a toggle comes back to the last other speed', () {
      const speed = MediaRowSpeed(tap: MediaSpeedTap.toggle);
      expect(speed.next(1, lastOther: 1.2), 1.2);
      expect(speed.next(1.2, lastOther: 1.2), 1);
    });
  });

  group('audio row', () {
    _row(
      'V-39, M-06: streams, whatever is here',
      (policy) => policy
          .controlOf(
            MediaItemKind.audio,
            const MediaStatus.icon(MediaStatusIcon.download),
            _idle,
          )
          .icon,
      android: MediaStatusIcon.play,
      ios: MediaStatusIcon.play,
      desktop: MediaStatusIcon.play,
      web: MediaStatusIcon.play,
    );
    _row(
      'V-39, M-03: what stands between the names on one line',
      (policy) => policy.audio.music.nameSeparator,
      android: null,
      ios: null,
      desktop: ' – ',
      web: ' — ',
    );
    _row(
      'V-39, M-03: the info line, and a time line of its own',
      (policy) => (policy.audio.info, policy.audio.timeLine),
      android: (MediaAudioInfo.performer, true),
      ios: (MediaAudioInfo.performer, false),
      desktop: (MediaAudioInfo.lengthAndSize, false),
      web: (MediaAudioInfo.lengthAndSize, false),
    );
    _row(
      'V-39, M-03: the time while playing',
      (policy) => policy.audio.clock?.textOf(_playing, total: _length),
      android: '1:05 / 3:07',
      ios: null,
      desktop: '1:05 / 3:07',
      web: '1:05',
    );
    _row(
      'V-39, M-03: the time at rest',
      (policy) => policy.audio.clock?.textOf(_idle, total: _length),
      android: '0:00 / 3:07',
      ios: null,
      desktop: '3:07',
      web: '3:07',
    );
    _row(
      'V-39, M-04: the cover fills the control',
      (policy) => policy.audio.cover,
      android: true,
      ios: true,
      desktop: true,
      web: true,
    );
    for (final (name, state, android, web) in [
      ('at rest', _idle, false, false),
      ('while playing', _playing, true, true),
      ('while paused part way', _paused, true, true),
      (
        'while paused at the start',
        const MediaPlaybackState.active(MediaPlaybackPhase.paused),
        true,
        false,
      ),
    ]) {
      _row(
        'V-39, M-05: a seek line $name',
        (policy) => policy.audio.seekLine?.shows(state),
        android: android,
        ios: null,
        desktop: null,
        web: web,
      );
    }
    _row(
      'V-39, M-05: where the seek line is, and whether it is moved live',
      (policy) => switch (policy.audio.seekLine) {
        final line? => (line.besideClock, line.buffered, line.seek.live),
        null => null,
      },
      android: (false, true, false),
      ios: null,
      desktop: null,
      web: (true, true, true),
    );
  });

  group('round row', () {
    _row(
      'V-42, P-52: loops silently, but one that is seen once',
      (policy) => (
        policy.round.loops(autoplay: true, lifetime: MediaLifetime.none),
        policy.round.loops(autoplay: true, lifetime: MediaLifetime.once),
        policy.round.loops(autoplay: false, lifetime: MediaLifetime.none),
      ),
      android: (true, false, false),
      ios: (true, false, false),
      desktop: (true, false, false),
      web: (true, false, false),
    );
    for (final (name, window, keyboard, android, ios) in [
      ('in portrait', const Size(400, 800), false, 372.0, 370.0),
      ('with the keyboard up', const Size(400, 800), true, 240.0, 370.0),
      ('in landscape', const Size(800, 400), false, 240.0, 404.0),
    ]) {
      _row(
        'V-42, P-53: the size of a playing round of 240, $name',
        (policy) =>
            policy.round.growth?.sizeOf(
              240,
              window: window,
              rowWidth: window.width - 10,
              keyboardUp: keyboard,
            ) ??
            240,
        android: android,
        ios: ios,
        desktop: 240,
        web: 240,
      );
    }
    test('V-42, P-53: a round never shrinks as it plays', () {
      const growth = MediaRoundGrowth(maxSize: 200);
      expect(
        growth.sizeOf(240, window: const Size(400, 800), rowWidth: 400),
        240,
      );
    });
    _row(
      'V-42, P-54: the time while playing',
      (policy) => policy.round.clock.textOf(_playing, total: _length),
      android: '02:02',
      ios: '1:05',
      desktop: '2:03',
      web: '2:02',
    );
    _row(
      'V-42, P-54: a mark while it is silent',
      (policy) => policy.round.mutedMark,
      android: false,
      ios: false,
      desktop: false,
      web: true,
    );
    for (final (name, state, columns) in [
      ('idle', _idle, [false, false, false, false]),
      ('playing', _playing, [false, true, false, false]),
      ('paused', _paused, [true, true, true, false]),
    ]) {
      _row(
        'V-30, P-28: a seek on the ring while $name',
        (policy) => policy.round.ring.allows(state),
        android: columns[0],
        ios: columns[1],
        desktop: columns[2],
        web: columns[3],
      );
    }
    _row(
      'V-30, P-28: moved live at most each, a hold scans, plays after',
      (policy) => switch (policy.round.ring) {
        final ring => (
          ring.live,
          ring.interval.inMilliseconds,
          ring.holdScans,
          ring.playsAfter,
        ),
      },
      android: (true, 100, true, true),
      ios: (true, 0, false, true),
      desktop: (false, 0, false, false),
      web: (false, 0, false, false),
    );
    _row(
      'V-30, P-28: where a press takes the ring of 200, at a quarter',
      (policy) => [
        // 30 and 50 in from the left, 70 from the middle at the knob, and
        // the middle.
        for (final at in const [
          Offset(30, 100),
          Offset(50, 100),
          Offset(162, 100),
          Offset(100, 100),
        ])
          policy.round.look.ring.takes(at, diameter: 200, progress: .25),
      ],
      android: [true, false, true, false],
      ios: [true, true, true, false],
      desktop: [true, false, true, false],
      web: [false, false, false, false],
    );
    _row(
      'V-42, P-53: the size at rest in a window 384 wide, and one of 900',
      (policy) => [
        for (final (side, width) in const [
          (384.0, ChromeWidthClass.compact),
          (900.0, ChromeWidthClass.expanded),
        ])
          policy.round.look.size.sizeOf(
            windowSide: side,
            widthClass: width,
            available: 500,
          ),
      ],
      android: [230, 500],
      ios: [212, 240],
      desktop: [240, 240],
      web: [240, 280],
    );
    _row(
      'V-30, P-28: how far the ring goes',
      (policy) => policy.round.ring.clamp(1),
      android: 1,
      ios: 0.99,
      desktop: 1,
      web: 1,
    );
    for (final (name, rows, visible, columns) in [
      ('4 rows away, out of view', 4, false, [true, false, true, false]),
      ('5 rows away, in view', 5, true, [false, true, true, false]),
      ('4 rows up, in view', -4, true, [true, true, true, false]),
    ]) {
      _row(
        'V-42, P-56: the chat follows to the next, $name',
        (policy) => policy.round.follow.follows(
          rows: rows,
          fromVisible: true,
          toVisible: visible,
        ),
        android: columns[0],
        ios: columns[1],
        desktop: columns[2],
        web: columns[3],
      );
    }
    _row(
      'V-42, P-57: what stands still while it plays',
      (policy) => policy.round.stills,
      android: MediaStillness.rounds,
      ios: MediaStillness.none,
      desktop: MediaStillness.everything,
      web: MediaStillness.videos,
    );
    _row(
      'V-42, P-58: the screen stays on',
      (policy) => policy.round.keepsScreenOn,
      android: true,
      ios: false,
      desktop: true,
      web: false,
    );
    _row(
      'V-42, P-59: when a wait shows: the first, a later one, in, out',
      (policy) => switch (policy.round.buffering) {
        final wait => [
          wait.first,
          wait.later,
          wait.fadeIn,
          wait.fadeOut,
        ].map((time) => time.inMilliseconds).join(', '),
      },
      android: '1000, 0, 0, 0',
      ios: '750, 750, 0, 0',
      desktop: '500, 500, 500, 200',
      web: '0, 0, 0, 0',
    );
  });

  group('every row', () {
    _row(
      'V-24, P-30: the moment an item counts as listened',
      (policy) => policy.opened.moment,
      android: ContentOpenedMoment.asked,
      ios: ContentOpenedMoment.playing,
      desktop: ContentOpenedMoment.playing,
      web: ContentOpenedMoment.progressed,
    );
    _row(
      'V-24, P-31: the unlistened mark goes before the server confirms',
      (policy) => policy.opened.showsAtOnce,
      android: true,
      ios: true,
      desktop: true,
      web: false,
    );
    _row(
      'V-43, P-65: where an item heard once plays',
      (policy) => policy.viewOnce,
      android: MediaViewOncePlay.ownSurface,
      ios: MediaViewOncePlay.ownSurface,
      desktop: MediaViewOncePlay.ownSurface,
      web: MediaViewOncePlay.elsewhere,
    );
    _row(
      'V-52, T-09: nothing recognised',
      (policy) => policy.transcription.empty,
      android: TranscriptionEmpty.notice,
      ios: TranscriptionEmpty.notice,
      desktop: TranscriptionEmpty.notice,
      web: TranscriptionEmpty.failure,
    );
    _row(
      'V-52, T-12: how long a transcript is kept, and its open state',
      (policy) => (policy.transcription.keep, policy.transcription.keepsOpen),
      android: (TranscriptionKeep.withMessage, true),
      ios: (TranscriptionKeep.withMessage, false),
      desktop: (TranscriptionKeep.session, false),
      web: (TranscriptionKeep.withMessage, false),
    );
    _row(
      'V-53, T-13: where the transcript stands',
      (policy) => policy.transcript.place,
      android: MediaTranscriptPlace.captionSlot,
      ios: MediaTranscriptPlace.underWaveform,
      desktop: MediaTranscriptPlace.underWaveform,
      web: MediaTranscriptPlace.afterRow,
    );
    _row(
      'V-53, T-14: the row keeps its top as a text of 21 % and 19 % opens',
      (policy) => (
        policy.transcript.keepsTop(210, listHeight: 1000),
        policy.transcript.keepsTop(190, listHeight: 1000),
      ),
      android: (true, false),
      ios: (true, true),
      desktop: (false, false),
      web: (true, true),
    );
    _row(
      'V-53, T-15: the stroke round the button at work',
      (policy) => policy.transcript.outline,
      android: 1.5,
      ios: 1.5,
      desktop: 1.5,
      web: 1.5,
    );
    _row(
      "V-53, T-16: the button's box, what it takes and its touch outset",
      (policy) => (
        policy.transcript.button,
        policy.transcript.room,
        policy.transcript.touchOutset,
      ),
      android: (const Size(30, 24), 34.0, 8.0),
      ios: (const Size(30, 30), 34.0, 0.0),
      desktop: (const Size(28, 22), 38.0, 0.0),
      web: (const Size(32, 24), 36.0, 0.0),
    );
    _row(
      "V-53, T-16: the radius of the button's box",
      (policy) => policy.transcript.radius,
      android: 8,
      ios: 10,
      desktop: 4,
      web: 5,
    );
    _row(
      'V-53, T-18: where the text is selected, and in the Copy',
      (policy) =>
          (policy.transcript.selection, policy.transcript.copiedWithMessage),
      android: (MediaTranscriptSelection.none, true),
      ios: (MediaTranscriptSelection.menuPreview, true),
      desktop: (MediaTranscriptSelection.inPlace, true),
      web: (MediaTranscriptSelection.inPlace, false),
    );
    _row(
      'V-53, T-07: the shortest load',
      (policy) => policy.transcript.shortestLoad.inMilliseconds,
      android: 350,
      ios: 0,
      desktop: 0,
      web: 0,
    );
    _row(
      'V-57, T-27: the word being said is tinted',
      (policy) => policy.transcript.highlight,
      android: const MediaWordHighlight(
        appear: Duration(milliseconds: 220),
        slide: Duration(milliseconds: 160),
      ),
      ios: null,
      desktop: null,
      web: null,
    );
  });

  group('the control', () {
    const cancel = MediaStatus.progress(0.4);
    const upload = MediaStatus.progress(0.4, upload: true);
    const policy = MediaRowPolicy.android();
    for (final (name, kind, transfer, playback, icon, arc) in [
      ('sending', MediaItemKind.voice, upload, _idle, 'cancel', true),
      (
        'sending and playing',
        MediaItemKind.voice,
        upload,
        _playing,
        'cancel',
        true,
      ),
      (
        'playing',
        MediaItemKind.voice,
        MediaStatus.none,
        _playing,
        'pause',
        false,
      ),
      ('paused', MediaItemKind.voice, MediaStatus.none, _paused, 'play', false),
      ('downloading', MediaItemKind.voice, cancel, _idle, 'cancel', true),
      (
        'downloading a stream',
        MediaItemKind.audio,
        cancel,
        _idle,
        'play',
        false,
      ),
      (
        'getting ready with all of it here',
        MediaItemKind.voice,
        MediaStatus.none,
        const MediaPlaybackState.active(MediaPlaybackPhase.loading),
        'pause',
        false,
      ),
      (
        'getting ready with all of a song here',
        MediaItemKind.audio,
        MediaStatus.none,
        const MediaPlaybackState.active(MediaPlaybackPhase.loading),
        'pause',
        false,
      ),
      (
        'waiting for the bytes of a stream',
        MediaItemKind.audio,
        const MediaStatus.icon(MediaStatusIcon.download),
        const MediaPlaybackState.active(MediaPlaybackPhase.loading),
        'pause',
        true,
      ),
      (
        'waiting for a stream that downloads',
        MediaItemKind.audio,
        cancel,
        const MediaPlaybackState.active(MediaPlaybackPhase.loading),
        'pause',
        true,
      ),
      (
        'waiting for a voice that downloads',
        MediaItemKind.voice,
        cancel,
        const MediaPlaybackState.active(MediaPlaybackPhase.loading),
        'cancel',
        true,
      ),
      (
        'queued',
        MediaItemKind.voice,
        MediaStatus.none,
        const MediaPlaybackState.queued(),
        'play',
        false,
      ),
    ]) {
      test('$name shows $icon${arc ? ' in an arc' : ''}', () {
        final status = policy.controlOf(kind, transfer, playback);
        expect((status.icon.name, status.arc), (icon, arc));
      });
    }
  });

  group('another design', () {
    test('changes one part and keeps the rest', () {
      const base = MediaRowPolicy.ios();
      final own = base.copyWith(
        voice: base.voice.copyWith(
          clock: const MediaRowClock(
            active: MediaClockForm.elapsedOfTotal,
            separator: ' of ',
          ),
          speed: base.voice.speed.copyWith(onRow: true, cycle: [1, 3]),
        ),
        audio: base.audio.copyWith(
          needsWholeFile: true,
          seekLine: const MediaSeekLine(
            seek: MediaRowSeek(reach: MediaSeekReach.always),
          ),
        ),
        round: base.round.copyWith(replaceGrowth: true),
      );

      expect(own.voice.clock.textOf(_playing, total: _length), '1:05 of 3:07');
      expect(own.voice.speed.next(1), 3);
      expect(own.voice.bars, base.voice.bars);
      expect(own.needsWholeFile(MediaItemKind.audio), isTrue);
      expect(own.round.growth, isNull);
      expect(own.round.clock, base.round.clock);
      expect(own.transcript, base.transcript);
    });

    test('goes with the media policy', () {
      const own = MediaRowPolicy.desktop();
      final policy = const MessageMediaPolicy.android().copyWith(rows: own);

      expect(policy.rows, own);
      expect(policy.fileStack, const MessageMediaPolicy.android().fileStack);
    });

    test('the web takes its own rows on every system', () {
      for (final platform in TargetPlatform.values) {
        expect(
          MessageMediaPolicy.web(platform: platform).rows.voice,
          MediaVoiceRowPolicy.web,
        );
      }
    });
  });

  test('what is left may be told down to its last whole second', () {
    MediaPlaybackState at(int milliseconds) => MediaPlaybackState.active(
      MediaPlaybackPhase.playing,
      position: Duration(milliseconds: milliseconds),
      duration: const Duration(milliseconds: 7300),
    );
    const plain = MediaRowClock(active: MediaClockForm.remaining);
    final exact = plain.copyWith(dropsStartedSecond: true);
    expect(exact, isNot(plain));
    for (final (played, byWholes, told) in [
      (0, '0:07', '0:07'),
      (400, '0:07', '0:06'),
      (6200, '0:01', '0:01'),
      (6400, '0:01', '0:00'),
      (7300, '0:00', '0:00'),
    ]) {
      expect(plain.textOf(at(played)), byWholes, reason: '$played');
      expect(exact.textOf(at(played)), told, reason: '$played');
    }
  });

  test('a clock without a length says so', () {
    const clock = MediaRowClock(active: MediaClockForm.elapsedOfTotal);
    expect(clock.textOf(_playing), '1:05 / -:--');
    expect(clock.textOf(_idle), '-:--');
  });

  test('the waveform of a voice heard once, by platform', () {
    expect(
      [for (final policy in _presets.values) policy.voice.once],
      const [
        MediaOnceWaveform.filledReversed,
        MediaOnceWaveform.filled,
        MediaOnceWaveform.asOthers,
        MediaOnceWaveform.asOthers,
      ],
    );
    final waveform = Waveform.fromPeaks(const [1, 2, 3, 4, 5, 6, 7, 8]);
    for (final once in MediaOnceWaveform.values) {
      expect(
        once.orderOf(waveform)!.peaks,
        once == MediaOnceWaveform.filledReversed
            ? const [8, 7, 6, 5, 4, 3, 2, 1]
            : waveform.peaks,
      );
      expect(once.orderOf(null), isNull);
    }
  });
}
