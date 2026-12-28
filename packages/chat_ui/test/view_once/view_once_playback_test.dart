/// What the rows on a view-once surface read, and that nothing they ask
/// changes the play.
///
/// **Seam:** `ViewOnceController.playback`, a `MediaItemPlayback`.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';

import 'view_once_rig.dart';

void main() {
  const id = MediaItemId('once-1');

  ViewOnceRig opened(FakeAsync async, {bool isRound = false}) {
    final rig = ViewOnceRig(autoFirstFrame: false);
    unawaited(rig.once.open(ViewOnceRig.request(isRound: isRound)));
    async.flushMicrotasks();
    return rig;
  }

  testWidgets('the open item is active where it is, any other idle', (
    tester,
  ) async {
    final rig = ViewOnceRig(autoFirstFrame: false);
    unawaited(rig.once.open(ViewOnceRig.request()));
    await tester.pump();
    final state = rig.once.playback.stateOf(id);
    final told = <MediaPlaybackState>[];
    void hear() => told.add(state.value);
    state.addListener(hear);
    rig.engine.advance(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 60));
    expect(
      told.last,
      const MediaPlaybackState.active(
        MediaPlaybackPhase.playing,
        position: Duration(seconds: 3),
        duration: Duration(seconds: 10),
      ),
    );
    expect(
      rig.once.playback.stateOf(const MediaItemId('other')).value,
      const MediaPlaybackState.idle(),
    );
    state.removeListener(hear);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    rig.once.dispose();
  });

  test('as it leaves the item stands where it was, then is idle', () {
    fakeAsync((async) {
      final rig = opened(async);
      final state = rig.once.playback.stateOf(id)..addListener(() {});
      rig.engine.advance(const Duration(seconds: 4));
      rig.once.close();
      expect(
        state.value,
        const MediaPlaybackState.active(
          MediaPlaybackPhase.playing,
          position: Duration(seconds: 4),
          duration: Duration(seconds: 10),
        ),
      );
      rig.once.left();
      expect(state.value, const MediaPlaybackState.idle());
      rig.once.dispose();
    });
  });

  test('V-43, P-66 a pause, a seek, a speed and a scan change nothing', () {
    fakeAsync((async) {
      final rig = opened(async);
      rig.engine.advance(const Duration(seconds: 2));
      final before = rig.engine.state.value;
      rig.once.playback
        ..toggle(id)
        ..seek(id, 0.9)
        ..beginScrub(id, pauses: true)
        ..endScrub(id, plays: true)
        ..setSpeed(id, 2)
        ..scan(id, 2)
        ..openTranscript(id);
      expect(rig.engine.state.value, before);
      expect(rig.once.position, const Duration(seconds: 2));
      expect(rig.phase, ViewOncePhase.playing);
      rig.once.dispose();
    });
  });

  test('a press on a held item goes on with it', () {
    fakeAsync((async) {
      final rig = opened(async);
      rig.sound
        ..give(const SoundVerdict.pause())
        ..give(const SoundVerdict.goOn(playing: false));
      expect(
        rig.once.playback.stateOf(id).value,
        isA<MediaPlaybackState$Active>().having(
          (it) => it.phase,
          'phase',
          MediaPlaybackPhase.paused,
        ),
      );
      rig.once.playback.toggle(id);
      expect(rig.phase, ViewOncePhase.playing);
      rig.once.dispose();
    });
  });

  test('P-65 a round video has its picture from the first frame until the '
      'surface has left', () {
    fakeAsync((async) {
      final rig = opened(async, isRound: true);
      final picture = rig.once.playback.pictureOf(id);
      final told = <bool>[];
      picture.addListener(() => told.add(picture.value != null));
      expect(rig.once.playback.playingRound.value, id);
      expect(picture.value, isNull);
      rig.engine.renderFirstFrame();
      rig.once.close();
      expect(picture.value, isNotNull);
      rig.once.left();
      expect(told, [true, false]);
      expect(rig.once.playback.playingRound.value, isNull);
      rig.once.dispose();
    });
  });

  test('a host that knows the loudness gives it to the row', () {
    final loud = ValueNotifier<MediaPlaybackLevel?>(null);
    addTearDown(loud.dispose);
    final rig = ViewOnceRig(level: loud);
    addTearDown(rig.once.dispose);
    expect(rig.once.playback.levelOf(id), same(loud));
  });
}
