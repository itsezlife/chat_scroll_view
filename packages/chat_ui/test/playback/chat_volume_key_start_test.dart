/// P-45: a volume key starts what the chat shows.
///
/// **Seam:** `ChatVolumeKeyStart` over the fake keys and player.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart' show MediaStartCandidate;
import 'package:mpx_core/mpx_core.dart' show RecordButton;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import '../record/chat_record_rig.dart';
import 'playback_entries.dart';

ChatPlaybackEntry _entry(MediaItemId id, MediaItemKind kind) =>
    ChatPlaybackEntry(
      chat: testChat,
      messageId: 1,
      item: MediaItem(
        id: id,
        kind: kind,
        descriptor: MediaItemFixtures.voice(id: id.toString()).descriptor,
      ),
    );

MediaStartCandidate _shown(
  String id, {
  double visible = 1,
  bool isOpened = false,
  MediaItemKind kind = MediaItemKind.round,
  MediaLifetime lifetime = MediaLifetime.none,
  bool isSending = false,
}) => MediaStartCandidate(
  id: MediaItemId(id),
  kind: kind,
  visible: visible,
  isOpened: isOpened,
  lifetime: lifetime,
  isSending: isSending,
);

void main() {
  late FakePlaybackVolumeKeys keys;
  late FakeSharedPlayer player;
  late ChatItemPlayback playback;
  late List<MediaStartCandidate> shown;

  ChatVolumeKeyStart over({
    SharedPlayerPolicy policy = SharedPlayerPolicy.$Android,
    ChatRecordController? record,
  }) {
    keys = FakePlaybackVolumeKeys();
    player = FakeSharedPlayer(policy: policy);
    playback = ChatItemPlayback(
      player: player,
      owner: testChat,
      entryOf: (id) => _entry(id, shown.firstWhere((it) => it.id == id).kind),
    );
    final start = ChatVolumeKeyStart(
      keys: keys,
      playback: playback,
      candidates: () => shown,
      record: record,
    )..isInFront = true;
    addTearDown(() {
      start.dispose();
      playback.dispose();
      player.dispose();
    });
    return start;
  }

  String? plays() => switch (player.voice.state.value) {
    PlaybackSlotState$Playing(:final item) => item.key.id,
    _ => null,
  };

  for (final (name, policy, candidates, expected) in [
    (
      'Android: the first that shows whole',
      SharedPlayerPolicy.$Android,
      [_shown('a', visible: .8), _shown('b', isOpened: true), _shown('c')],
      'b',
    ),
    (
      'iOS: the first nobody saw, over 70 %',
      SharedPlayerPolicy.$IOS,
      [_shown('a', isOpened: true), _shown('b', visible: .6), _shown('c')],
      'c',
    ),
    (
      'neither one played once nor one being sent',
      SharedPlayerPolicy.$Android,
      [
        _shown('a', lifetime: MediaLifetime.once),
        _shown('b', isSending: true),
        _shown('c'),
      ],
      'c',
    ),
    (
      'a video does not play in its row',
      SharedPlayerPolicy.$Android,
      [_shown('a', kind: MediaItemKind.video)],
      null,
    ),
    (
      'nothing on screen',
      SharedPlayerPolicy.$Android,
      [_shown('a', visible: 0)],
      null,
    ),
  ]) {
    test(name, () {
      shown = candidates;
      over(policy: policy);
      expect(keys.press(), expected != null, reason: 'the press is used');
      expect(
        plays(),
        expected == null ? null : MediaItemId(expected).toString(),
      );
    });
  }

  test('while it plays the keys are the volume again', () {
    shown = [_shown('a'), _shown('b')];
    over();
    expect(keys.press(), isTrue);
    final playing = plays();
    for (var i = 0; i < 10; i++) {
      expect(keys.press(), isFalse);
    }
    expect(plays(), playing);
  });

  test('only a chat in front hears them', () {
    shown = [_shown('a')];
    final start = over()..isInFront = false;
    expect(keys.press(), isFalse);
    start
      ..isInFront = true
      ..isInFront = true
      ..dispose()
      ..isInFront = true;
    expect(keys.press(), isFalse);
    expect(plays(), isNull);
  });

  test(
    'over a recording nothing starts',
    () => fakeAsync((async) {
      shown = [_shown('a')];
      final chat = ChatRecordRig(async);
      over(record: chat.record);
      chat.lock();
      expect(keys.press(), isFalse);
      chat.record.tap(RecordButton.cancel);
      async.elapse(const Duration(seconds: 1));
      expect(keys.press(), isTrue);
    }),
  );
}
