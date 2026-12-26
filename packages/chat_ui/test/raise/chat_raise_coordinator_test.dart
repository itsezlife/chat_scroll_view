/// R-62...R-66, V-20: the phone raised over an open chat.
///
/// **Seam:** `ChatRaiseCoordinator` over the fake detector, player and record
/// session.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import '../playback/playback_entries.dart';
import '../record/chat_record_rig.dart';

final class _Rig {
  _Rig(
    this.async, {
    ChatRaisePolicy policy = ChatRaisePolicy.$Android,
    List<ChatPlaybackEntry> entries = const [],
    bool records = true,
  }) : entries = [...entries],
       chat = ChatRecordRig(async) {
    detector.use(RaiseUse.start);
    playback = ChatItemPlayback(
      player: player,
      owner: testChat,
      entryOf: (id) =>
          this.entries.where((entry) => entry.item.id == id).firstOrNull,
      queueOf: (entry, start) {
        starts.add(start);
        return null;
      },
    );
    raise = ChatRaiseCoordinator(
      detector: detector,
      policy: policy,
      playback: playback,
      entries: () => this.entries,
      facts: () => facts,
      record: records ? chat.record : null,
    )..isInFront = true;
    addTearDown(() {
      raise.dispose();
      playback.dispose();
      player.dispose();
    });
  }

  final FakeAsync async;
  final List<ChatPlaybackEntry> entries;
  final ChatRecordRig chat;
  final FakeRaiseDetector detector = FakeRaiseDetector();
  final FakeSharedPlayer player = FakeSharedPlayer(
    policy: SharedPlayerPolicy.$Android,
  );
  final List<PlaybackStart> starts = [];
  late final ChatItemPlayback playback;
  late final ChatRaiseCoordinator raise;
  ChatRaiseFacts facts = const ChatRaiseFacts();

  String? get plays => switch (player.voice.state.value) {
    PlaybackSlotState$Playing(:final item) => item.key.id,
    _ => null,
  };

  void up({Duration recordAfter = Duration.zero}) {
    detector.raise(recordAfter: recordAfter);
    async.flushMicrotasks();
  }

  void down() {
    detector.lower();
    async.flushMicrotasks();
  }
}

void main() {
  void check(String name, void Function(FakeAsync async) body) =>
      test(name, () => fakeAsync(body));

  check('the oldest unheard one that came in plays, as raised', (async) {
    final rig = _Rig(
      async,
      entries: [
        voiceEntry(1, isIncoming: false),
        voiceEntry(2, isOpened: true),
        voiceEntry(3),
        voiceEntry(4),
      ],
    )..up();
    expect(rig.plays, '${rig.entries[2].item.id}');
    expect(rig.starts, [PlaybackStart.raised]);
    expect(rig.chat.phase, isA<RecordPhase$Idle>());
  });

  check('with nothing to hear it records, with the raised start', (async) {
    final rig = _Rig(async, entries: [voiceEntry(2, isOpened: true)])..up();
    expect(rig.plays, isNull);
    expect(rig.chat.phase, isA<RecordPhase$RecordingHeld>());
    expect(rig.chat.record.isRaised, isTrue);
    expect(rig.chat.moments, ['raised']);
  });

  check('the recording waits its time, and lowered before it is off', (async) {
    final rig = _Rig(async)..up(recordAfter: const Duration(seconds: 1));
    async.elapse(const Duration(milliseconds: 999));
    expect(rig.chat.phase, isA<RecordPhase$Idle>());
    async.elapse(const Duration(milliseconds: 1));
    expect(rig.chat.phase, isA<RecordPhase$RecordingHeld>());

    final other = _Rig(async)..up(recordAfter: const Duration(seconds: 1));
    async.elapse(const Duration(milliseconds: 500));
    other.down();
    async.elapse(const Duration(seconds: 5));
    expect(other.chat.phase, isA<RecordPhase$Idle>());
  });

  check('what waited is asked for again when its time comes', (async) {
    final rig = _Rig(async)..up(recordAfter: const Duration(seconds: 1));
    rig.facts = const ChatRaiseFacts(isEditing: true);
    async.elapse(const Duration(seconds: 2));
    expect(rig.chat.phase, isA<RecordPhase$Idle>());
  });

  check('lowered while it records: the preview; raised again it goes on', (
    async,
  ) {
    final rig = _Rig(async)..up();
    rig.chat.session.record(const Duration(seconds: 2));
    rig.down();
    expect(rig.chat.phase, isA<RecordPhase$Preview>());
    rig.up();
    expect(rig.chat.phase, isA<RecordPhase$RecordingLocked>());
    rig.down();
    expect(rig.chat.phase, isA<RecordPhase$Preview>());
  });

  check('a take made by hand keeps everything still on Android, not on iOS', (
    async,
  ) {
    for (final (policy, matcher) in [
      (ChatRaisePolicy.$Android, isNull),
      (ChatRaisePolicy.$IOS, isNotNull),
    ]) {
      final rig = _Rig(async, policy: policy, entries: [voiceEntry(1)]);
      rig.chat.preview(seconds: 2);
      rig.up();
      expect(rig.plays, matcher);
      expect(rig.chat.phase, isA<RecordPhase$Preview>());
    }
  });

  check('something paused in the player keeps it from starting', (async) {
    final rig = _Rig(async, entries: [voiceEntry(1)]);
    rig.playback
      ..toggle(rig.entries.first.item.id)
      ..toggle(rig.entries.first.item.id);
    rig
      ..starts.clear()
      ..up();
    expect(rig.starts, isEmpty);
    expect(rig.plays, isNull);
    expect(rig.chat.phase, isA<RecordPhase$Idle>());
  });

  check('no right to a voice message: iOS plays, neither records', (async) {
    for (final policy in [ChatRaisePolicy.$Android, ChatRaisePolicy.$IOS]) {
      final rig = _Rig(async, policy: policy, entries: [voiceEntry(1)]);
      rig.chat.capabilities.set(denying(voice: true));
      rig.up();
      expect(rig.plays, policy == ChatRaisePolicy.$IOS ? isNotNull : isNull);
      final silent = _Rig(async, policy: policy, records: false)..up();
      expect(silent.chat.phase, isA<RecordPhase$Idle>());
      expect(rig.chat.feedback.denials, isEmpty);
    }
  });

  check('only a chat in front hears it; leaving is as lowering', (async) {
    final rig = _Rig(async)
      ..raise.isInFront = false
      ..up();
    expect(rig.chat.phase, isA<RecordPhase$Idle>());
    rig
      ..down()
      ..raise.isInFront = true
      ..raise.isInFront = true
      ..up();
    expect(rig.detector.surfaces, hasLength(1));
    rig.chat.session.record(const Duration(seconds: 2));
    rig.raise.isInFront = false;
    expect(rig.chat.phase, isA<RecordPhase$Preview>());
    expect(rig.detector.surfaces, isEmpty);
  });

  check('after it is disposed it enters nothing', (async) {
    final rig = _Rig(async)
      ..up(recordAfter: const Duration(seconds: 1))
      ..raise.dispose()
      ..raise.dispose()
      ..raise.isInFront = true;
    async.elapse(const Duration(seconds: 2));
    expect(rig.detector.surfaces, isEmpty);
    expect(rig.chat.phase, isA<RecordPhase$Idle>());
  });

  check('raised and lowered in a burst, it ends lowered', (async) {
    final rig = _Rig(async);
    for (var i = 0; i < 10; i++) {
      rig.detector
        ..raise()
        ..lower();
    }
    async.elapse(const Duration(seconds: 1));
    expect(rig.chat.phase, isA<RecordPhase$Idle>());
  });
}
