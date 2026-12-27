/// The rules of a view-once item, per platform: the whole table.
///
/// **Seam:** `ViewOncePolicy`, a plain value.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundKind, SoundPlatform;

/// One row of the table: what the policy says, for Android, iOS, the desktop
/// and the web.
typedef _Row = (Object? Function(ViewOncePolicy policy), List<Object?>);

final Map<String, _Row> _table = {
  'V-43, P-65 where it plays': (
    (it) => it.place,
    [
      ViewOncePlace.surface,
      ViewOncePlace.surface,
      ViewOncePlace.surface,
      ViewOncePlace.elsewhere,
    ],
  ),
  'V-43, P-67 refused with the sound off': (
    (it) => it.refusesSilent,
    [
      ViewOnceSide.incoming,
      ViewOnceSide.none,
      ViewOnceSide.none,
      ViewOnceSide.none,
    ],
  ),
  'V-43, P-67 refused while the screen is recorded': (
    (it) => it.refusesRecorded,
    [false, true, false, false],
  ),
  'V-43, P-67 a screenshot closes it': (
    (it) => it.closesAtScreenshot,
    [
      ViewOnceChats.none,
      ViewOnceChats.personal,
      ViewOnceChats.none,
      ViewOnceChats.none,
    ],
  ),
  'V-43, P-67 kept out of screenshots': (
    (it) => it.hidesFromScreenshots,
    [true, false, true, false],
  ),
  'V-43, P-67 the screen stays on': (
    (it) => it.keepsAwake,
    [true, true, false, false],
  ),
  'V-04, A-13 the claim of a voice message': (
    (it) => it.voiceSound,
    [
      SoundKind.videoSound,
      SoundKind.voiceMessage,
      SoundKind.voiceMessage,
      SoundKind.voiceMessage,
    ],
  ),
  'V-04, A-13 the claim of a round video': (
    (it) => it.roundSound,
    [
      SoundKind.videoSound,
      SoundKind.roundMessage,
      SoundKind.roundMessage,
      SoundKind.roundMessage,
    ],
  ),
  'V-43 it plays on in the background': (
    (it) => it.playsInBackground,
    [true, true, true, true],
  ),
  'P-68 whose are opened by it': (
    (it) => it.counts,
    [
      ViewOnceSide.incoming,
      ViewOnceSide.incoming,
      ViewOnceSide.incoming,
      ViewOnceSide.incoming,
    ],
  ),
  'V-43, P-68 when the content goes': (
    (it) => it.consumes,
    [
      ViewOnceConsume.closing,
      ViewOnceConsume.playing,
      ViewOnceConsume.closing,
      ViewOnceConsume.closing,
    ],
  ),
  'V-43, P-67 a back asks': (
    (it) => it.asksOnBack,
    [
      ViewOnceSide.incoming,
      ViewOnceSide.none,
      ViewOnceSide.none,
      ViewOnceSide.none,
    ],
  ),
  'V-43, P-67 a press outside closes': (
    (it) => it.closesOutside,
    [
      ViewOnceSide.outgoing,
      ViewOnceSide.both,
      ViewOnceSide.none,
      ViewOnceSide.none,
    ],
  ),
  'V-43, P-67 it takes every key': (
    (it) => it.takesKeys,
    [false, false, true, false],
  ),
  'V-43, P-66 the hint': (
    (it) => it.hint,
    const [
      ViewOnceHintRule(stays: Duration(milliseconds: 3500), inOwnChat: false),
      ViewOnceHintRule(
        delay: Duration(milliseconds: 300),
        stays: Duration(seconds: 3),
        times: 2,
      ),
      ViewOnceHintRule(),
      ViewOnceHintRule(),
    ],
  ),
  'C6 the hint of a photo or a video': (
    (it) => it.picture.hint,
    const [
      ViewOnceHintRule(stays: Duration(milliseconds: 3500), times: 3),
      ViewOnceHintRule(stays: Duration(seconds: 3), times: 2),
      ViewOnceHintRule(),
      ViewOnceHintRule(),
    ],
  ),
  'C6 a screenshot closes a photo or a video': (
    (it) => it.picture.closesAtScreenshot,
    List.filled(4, ViewOnceChats.none),
  ),
  'C6 a photo or a video closes when its message goes': (
    (it) => it.picture.closesWhenGone,
    List.filled(4, false),
  ),
  'a video whose time is over': (
    (it) => it.picture.timed.video,
    [
      ViewOnceVideoEnd.playsThrough,
      ViewOnceVideoEnd.lasts,
      ViewOnceVideoEnd.closes,
      ViewOnceVideoEnd.closes,
    ],
  ),
  'the mark of one for some seconds that waits to be opened': (
    (it) => it.picture.timed.marksWaiting,
    [false, true, false, false],
  ),
};

void main() {
  const platforms = [
    SoundPlatform.android,
    SoundPlatform.ios,
    SoundPlatform.desktop,
    SoundPlatform.web,
  ];
  for (final MapEntry(key: name, value: (read, wanted)) in _table.entries) {
    for (final (index, platform) in platforms.indexed) {
      test('$name: ${platform.name}', () {
        expect(read(ViewOncePolicy.of(platform)), wanted[index]);
      });
    }
  }

  test('V-43 a host changes one value and keeps the rest', () {
    const mine = ViewOncePolicy.android;
    final changed = mine.copyWith(asksOnBack: ViewOnceSide.none);
    expect(changed, isNot(mine));
    expect(changed.copyWith(asksOnBack: ViewOnceSide.incoming), mine);
    final cut = mine.copyWith(
      picture: mine.picture.copyWith(
        timed: mine.picture.timed.copyWith(video: ViewOnceVideoEnd.closes),
      ),
    );
    expect(cut, isNot(mine));
    expect(cut.picture.hint, mine.picture.hint);
  });
}
