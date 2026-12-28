/// V-16, S-62: a take heard before it is sent, shown in the player bar.
///
/// **Seam:** `RecordPreviewSlot` over the fake record session, in a
/// `PlayerBarController` over the fake player.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import '../player/player_bar_rig.dart';

const _length = Duration(seconds: 8);

final class _Rig {
  _Rig(this.async, {PlayerBarPolicy policy = PlayerBarPolicy.desktop})
    : bar = PlayerBarRig(policy: policy, mayAct: (action, _) => false) {
    bar.bar.preview = slot;
    session.start('chat');
    async.flushMicrotasks();
    session
      ..lock()
      ..record(_length)
      ..stopToPreview();
    async.flushMicrotasks();
  }

  final FakeAsync async;
  final PlayerBarRig bar;
  final FakeRecordSession session = FakeRecordSession(
    skin: const RecordSkinPolicy(previewInBar: true),
  );
  late final RecordPreviewSlot slot = RecordPreviewSlot.of(session)!;

  RecordPlayback get playback =>
      (session.phase.value as RecordPhase$Preview).playback!;
}

void main() {
  void check(String name, void Function(_Rig rig) body) => test(
    name,
    () => fakeAsync((async) {
      final rig = _Rig(async);
      body(rig);
      rig.bar.bar.dispose();
      rig.slot.dispose();
    }),
  );

  test('only where the platform has it there', () {
    for (final (skin, matcher) in [
      (const RecordSkinPolicy(), isNull),
      (const RecordSkinPolicy(previewInBar: true), isNotNull),
    ]) {
      expect(RecordPreviewSlot.of(FakeRecordSession(skin: skin)), matcher);
    }
  });

  check('the bar shows it from its first play, with no more than it can do', (
    rig,
  ) {
    expect(rig.bar.isHidden, isTrue, reason: 'it was not played yet');
    rig.session.playPreview();
    final shown = rig.bar.shown;
    expect(shown.phase, PlayerBarPhase.playing);
    expect(shown.item.kind, SoundKind.voiceMessage);
    expect(shown.duration, _length);
    expect(shown.controls, isEmpty);
    expect(shown.opens, PlayerBarOpens.nothing);
    expect(shown.canSwipe, isFalse);

    rig.session.listen(const Duration(seconds: 3));
    expect(rig.bar.bar.position, const Duration(seconds: 3));
  });

  check('nothing tells how loud it is, playing or not', (rig) {
    expect(rig.slot.level.value, isNull);
    rig.session.playPreview();
    expect(rig.slot.level.value, isNull);
  });

  check('it is paused and played from the bar, nobody asked', (rig) {
    rig.session.playPreview();
    rig.bar.bar.toggle();
    expect(rig.playback.isPlaying, isFalse);
    expect(rig.bar.shown.phase, PlayerBarPhase.paused);
    rig.bar.bar.toggle();
    expect(rig.playback.isPlaying, isTrue);
  });

  check('it stands in front of what the player holds, which comes back', (rig) {
    rig.bar.player.play(PlayerBarRig.voice('a'));
    expect(rig.bar.shown.item.key.id, 'a');
    rig.session.playPreview();
    expect(rig.bar.shown.item.key.id, isNot('a'));
    rig.session.cancel();
    expect(rig.bar.shown.item.key.id, 'a');
  });

  check('closed it is paused and waits on, the player untouched', (rig) {
    rig.bar.player.play(PlayerBarRig.music('song'));
    rig.session.playPreview();
    rig.bar.bar.close();
    expect(rig.playback.isPlaying, isFalse);
    expect(rig.bar.shown.item.key.id, 'song');
    rig.session.playPreview();
    expect(rig.bar.shown.item.key.id, isNot('song'));
  });

  check('its line moves it, and it goes on from there', (rig) {
    rig.session.playPreview();
    if (rig.bar.shown.progress != PlayerBarProgress.seeks) return;
    rig.bar.bar
      ..beginSeek()
      ..seekTo(const Duration(seconds: 5));
    expect(rig.playback.isPlaying, isFalse);
    rig.bar.bar.endSeek();
    expect(rig.playback.position, const Duration(seconds: 5));
    expect(rig.playback.isPlaying, isTrue);
  });

  check('a preview taken from the bar goes from it', (rig) {
    rig.session.playPreview();
    rig.bar.bar.preview = null;
    expect(rig.bar.isHidden, isTrue);
  });
}
