/// What each platform decides about recording in a chat, and what each cue of
/// a session plays there.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  const holdsSend = ChatRecordSlowMode.holdsSend;
  const holdsStart = ChatRecordSlowMode.holdsStart;
  const table = {
    SoundPlatform.android: (holdsSend, true, 500, false, 100),
    SoundPlatform.ios: (holdsSend, true, 400, false, null),
    SoundPlatform.desktop: (holdsStart, true, 400, false, null),
    SoundPlatform.web: (holdsStart, false, 400, true, null),
  };
  for (final MapEntry(
        key: platform,
        value: (slowMode, activity, guard, asks, hint),
      )
      in table.entries) {
    test('V-10 V-18 R-23 R-28 R-38 ${platform.name}', () {
      final policy = ChatRecordPolicy.of(platform);
      expect(policy.gesture, RecordGesturePolicies.of(platform));
      expect(policy.slowMode, slowMode);
      expect(policy.sendsActivity, activity);
      expect(policy.sendGuard, Duration(milliseconds: guard));
      expect(policy.asksOnPressOutside, asks);
      expect(
        policy.hintsUnder,
        hint == null ? null : Duration(milliseconds: hint),
      );
      expect(policy.showsBeforeAccess, isFalse, reason: 'TB-10 TB-11');
    });
  }

  test('R15 every cue of a session has one stock moment', () {
    expect(ChatRecordPolicy.standardMoments, {
      RecordCue.started: ChromeMoment.recordStarted,
      RecordCue.raised: ChromeMoment.recordStarted,
      RecordCue.locked: ChromeMoment.recordLocked,
      RecordCue.paused: ChromeMoment.recordPaused,
      RecordCue.resumed: ChromeMoment.recordResumed,
      RecordCue.stopped: ChromeMoment.recordPaused,
      RecordCue.sent: ChromeMoment.recordSent,
      RecordCue.cancelled: ChromeMoment.recordCancelled,
      RecordCue.previewDeleted: ChromeMoment.recordPreviewDeleted,
      RecordCue.tooShort: ChromeMoment.recordTooShort,
      RecordCue.refused: ChromeMoment.recordRefused,
      RecordCue.kindSwitched: ChromeMoment.recordKindSwitched,
    });
    expect(ChatRecordPolicy.standardMoments.keys.toSet(), {
      ...RecordCue.values,
    });
  });

  test('a host replaces any part', () {
    final own = ChatRecordPolicy.android.copyWith(
      gesture: RecordGesturePolicies.web,
      slowMode: holdsStart,
      sendsActivity: false,
      sendGuard: Duration.zero,
      deniedRepeatWindow: Duration.zero,
      asksOnPressOutside: true,
      hintsUnder: Duration.zero,
      showsBeforeAccess: true,
      moments: const {},
    );
    expect(own.gesture, RecordGesturePolicies.web);
    expect(own.slowMode, holdsStart);
    expect(own.sendsActivity, isFalse);
    expect(own.sendGuard, Duration.zero);
    expect(own.deniedRepeatWindow, Duration.zero);
    expect(own.asksOnPressOutside, isTrue);
    expect(own, isNot(own.copyWith(asksOnPressOutside: false)));
    expect(own.hintsUnder, Duration.zero);
    expect(own.showsBeforeAccess, isTrue);
    expect(own, isNot(own.copyWith(showsBeforeAccess: false)));
    expect(own.moments, isEmpty);
    expect(own, isNot(ChatRecordPolicy.android));
    expect(ChatRecordPolicy.android.copyWith(), ChatRecordPolicy.android);
  });
}
