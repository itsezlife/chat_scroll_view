/// The rows' playback over the app's shared player: what a row reads of its
/// item and what its intents do.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import 'playback_chat.dart';
import 'playback_entries.dart';

void main() {
  const tick = Duration(milliseconds: 1);
  late FakeSharedPlayer player;
  late Map<MediaItemId, ChatPlaybackEntry> entries;
  late ChatItemPlayback playback;

  ChatPlaybackEntry put(ChatPlaybackEntry entry) =>
      entries[entry.item.id] = entry;

  ChatItemPlayback over(SharedPlayer player, {ChatPlaybackQueueOf? queueOf}) {
    final made = ChatItemPlayback(
      player: player,
      owner: testChat,
      entryOf: (id) => entries[id],
      queueOf: queueOf,
      interval: tick,
    );
    addTearDown(made.dispose);
    return made;
  }

  late MediaItemId a;
  late MediaItemId b;

  setUp(() {
    player = FakeSharedPlayer(policy: SharedPlayerPolicy.$Android);
    entries = {};
    a = put(voiceEntry(1)).item.id;
    b = put(voiceEntry(2)).item.id;
    playback = over(player);
  });

  tearDown(() => player.dispose());

  group('keeps the contract:', () {
    for (final MapEntry(key: name, value: run)
        in MediaItemPlaybackContract.cases.entries) {
      test(name, () async {
        final refused = voiceEntry(3);
        final player = FakeSharedPlayer(unplayable: {refused.key});
        put(refused);
        addTearDown(player.dispose);
        await run(
          MediaItemPlaybackHarness(
            playback: over(player),
            item: a,
            other: b,
            refused: refused.item.id,
            settle: pumpEventQueue,
            tick: () async {
              player.voice.position += const Duration(seconds: 1);
              await Future<void>.delayed(tick * 5);
            },
          ),
        );
      });
    }
  });

  test('a start asks for the queue of the row, once', () {
    final queues = <PlaybackQueue>[];
    final playback = over(
      player,
      queueOf: (entry, _) {
        queues.add(PlaybackList([entry.toItem()!]));
        return queues.last;
      },
    )..toggle(a);
    expect(player.voice.queue.value, same(queues.single));
    playback
      ..toggle(a)
      ..toggle(a);
    expect(queues, hasLength(1));
  });

  test('the queue is told how the item was started', () {
    final starts = <PlaybackStart>[];
    over(
        player,
        queueOf: (entry, start) {
          starts.add(start);
          return null;
        },
      )
      ..toggle(a)
      ..start(b, how: PlaybackStart.raised);
    expect(starts, [PlaybackStart.pressed, PlaybackStart.raised]);
    expect(player.voice.state.value.item?.key.id, '$b');
  });

  test('a start plays what waits paused, and leaves alone what plays', () {
    playback
      ..toggle(a)
      ..toggle(a)
      ..start(a);
    expect(player.voice.state.value, isA<PlaybackSlotState$Playing>());
    playback.start(a);
    expect(player.voice.state.value, isA<PlaybackSlotState$Playing>());
  });

  test('V-43 what plays once never plays in its row', () {
    final once = ChatPlaybackEntry(
      chat: const CachedChatId('7'),
      messageId: 9,
      item: MediaItemFixtures.voice(id: 'once', lifetime: MediaLifetime.once),
      isIncoming: true,
    );
    put(once);
    playback
      ..toggle(once.item.id)
      ..seek(once.item.id, 0.5)
      ..toggle(once.item.id);
    expect(player.voice.state.value, isA<PlaybackSlotState$Empty>());
    expect(
      playback.stateOf(once.item.id).value,
      isNot(isA<MediaPlaybackState$Active>()),
    );
  });

  test('an item moved while it was idle starts there', () {
    playback
      ..seek(a, 0.5)
      ..toggle(a);
    expect(player.voice.position, const Duration(seconds: 6));
  });

  test('without a move it starts where the player left it', () {
    final kept = ChatItemPlayback(
      player: player,
      owner: testChat,
      entryOf: (id) => entries[id],
      startOf: (entry) => const Duration(seconds: 3),
    );
    addTearDown(kept.dispose);
    expect(
      kept.stateOf(a).value,
      const MediaPlaybackState.idle(start: Duration(seconds: 3)),
    );
  });

  test('music under a voice is in the other slot', () {
    final song = put(
      ChatPlaybackEntry(
        chat: testChat,
        messageId: 9,
        item: MediaItemFixtures.audio(),
      ),
    ).item.id;
    MediaPlaybackState$Active state(MediaItemId id) =>
        playback.stateOf(id).value as MediaPlaybackState$Active;

    playback.toggle(song);
    expect(state(song).inOtherSlot, isFalse);
    playback.toggle(a);
    expect(state(song).inOtherSlot, isTrue);
    expect(state(a).inOtherSlot, isFalse);
  });

  test('a listener hears that its music went under a voice', () {
    final song = put(
      ChatPlaybackEntry(
        chat: testChat,
        messageId: 9,
        item: MediaItemFixtures.audio(),
      ),
    ).item.id;
    playback.toggle(song);
    var told = 0;
    playback.stateOf(song).addListener(() => told++);
    playback.toggle(a);
    expect(told, 1);
  });

  for (final (problem, refusal) in [
    (PlaybackProblem.callInProgress, MediaPlaybackRefusal.callActive),
    (PlaybackProblem.microphoneTaken, MediaPlaybackRefusal.microphoneTaken),
    (PlaybackProblem.activationFailed, MediaPlaybackRefusal.activationFailed),
    (PlaybackProblem.unplayable, MediaPlaybackRefusal.unplayable),
    (PlaybackProblem.missing, MediaPlaybackRefusal.missing),
  ]) {
    test('${problem.name} is told to the row as ${refusal.name}', () {
      player.refuseNext = problem;
      playback.toggle(a);
      expect(
        playback.stateOf(a).value,
        MediaPlaybackState.idle(refusal: refusal),
      );
      expect(playback.stateOf(b).value, const MediaPlaybackState.idle());
      playback.toggle(a);
      expect(playback.stateOf(a).value, isA<MediaPlaybackState$Active>());
    });
  }

  test('an item that failed as it played is idle where it was', () {
    final item = entries[a]!.toItem()!;
    player.voice.show(
      PlaybackSlotState$Failed(
        item,
        PlaybackProblem.missing,
        position: const Duration(seconds: 4),
      ),
    );
    expect(
      playback.stateOf(a).value,
      const MediaPlaybackState.idle(
        start: Duration(seconds: 4),
        refusal: MediaPlaybackRefusal.missing,
      ),
    );
    playback.toggle(a);
    expect(playback.stateOf(a).value, isA<MediaPlaybackState$Active>());
  });

  test('what is loaded around the position is told', () {
    player.voice.show(
      PlaybackSlotState$Playing(
        entries[a]!.toItem()!,
        position: const Duration(seconds: 5),
        duration: const Duration(seconds: 12),
        buffered: [
          PlayerTimeRange(Duration.zero, const Duration(seconds: 2)),
          PlayerTimeRange(
            const Duration(seconds: 4),
            const Duration(seconds: 9),
          ),
        ],
      ),
    );
    final state = playback.stateOf(a).value as MediaPlaybackState$Active;
    expect(
      state.buffered,
      const MediaTimeRange(Duration(seconds: 4), Duration(seconds: 9)),
    );
  });

  test('intents of an item in a slot reach that slot', () {
    playback
      ..toggle(a)
      ..setSpeed(a, 1.5)
      ..scan(a, 2);
    expect(player.voice.state.value.speed, 1.5);
    expect(player.voice.scanRate, 2);
    playback.scan(b, 4);
    expect(player.voice.scanRate, 2);
  });

  test('a playing round video is told, and its picture once it is there', () {
    final round = put(
      ChatPlaybackEntry(
        chat: testChat,
        messageId: 8,
        item: MediaItemFixtures.round(),
      ),
    ).item.id;
    final rounds = <MediaItemId?>[];
    playback.playingRound.addListener(
      () => rounds.add(playback.playingRound.value),
    );
    final picture = playback.pictureOf(round);
    var pictures = 0;
    picture.addListener(() => pictures++);
    playback.toggle(round);
    expect(rounds, [round]);
    expect(picture.value, isNull);

    player.voice.picture.value = const PlayerState(
      textureId: 4,
      videoSize: Size(10, 10),
      firstFrameRendered: true,
    );
    expect(picture.value, isNotNull);
    expect(pictures, 1);
    expect(playback.pictureOf(a).value, isNull);

    playback.toggle(a);
    expect(rounds, [round, null]);
    expect(picture.value, isNull);
  });

  test('P-51 an item is as loud as its slot, read only while listened to', () {
    // The fake's own notifier.
    // ignore: invalid_use_of_protected_member
    bool isRead() => player.voice.level.hasListeners;
    final level = playback.levelOf(a);
    final told = <MediaPlaybackLevel?>[];
    void listen() => told.add(level.value);
    playback.toggle(a);
    expect(isRead(), isFalse);
    level.addListener(listen);
    expect(isRead(), isTrue);
    player.voice.level.value = const PlaybackLevel(0.5, bands: [0.25, 1]);
    expect(told, [
      const MediaPlaybackLevel(0.5, bands: [0.25, 1]),
    ]);
    expect(playback.levelOf(b).value, isNull, reason: 'it does not play');

    playback.toggle(b);
    expect(isRead(), isFalse, reason: 'the slot is another\'s');
    expect(level.value, isNull);
    playback.toggle(a);
    expect(isRead(), isTrue);
    level.removeListener(listen);
    expect(isRead(), isFalse);
  });

  test('the level and the transcript are the host\'s', () {
    final level = ValueNotifier<MediaPlaybackLevel?>(MediaPlaybackLevel.silent);
    addTearDown(level.dispose);
    final asked = <MediaItemId>[];
    final hosted = ChatItemPlayback(
      player: player,
      owner: testChat,
      entryOf: (id) => entries[id],
      level: (_) => level,
      onTranscript: asked.add,
    )..openTranscript(a);
    addTearDown(hosted.dispose);
    expect(hosted.levelOf(a).value, MediaPlaybackLevel.silent);
    expect(asked, [a]);
  });

  test('an item the rows do not have starts nothing', () {
    playback.toggle(const MediaItemId('gone'));
    expect(player.played, isEmpty);
  });

  test('the position ticks only while someone looks and it plays', () async {
    playback.toggle(a);
    final state = playback.stateOf(a);
    var told = 0;
    void hear() => told++;
    state.addListener(hear);
    playback.toggle(a);
    told = 0;
    player.voice.position = const Duration(seconds: 2);
    await Future<void>.delayed(tick * 5);
    expect(told, 0);
    state.removeListener(hear);
  });

  testWidgets('a row that plays is told of the position on every frame of a '
      'usual screen', (tester) async {
    final playback = ChatItemPlayback(
      player: player,
      owner: testChat,
      entryOf: (id) => entries[id],
    )..toggle(a);
    final state = playback.stateOf(a);
    final told = <Duration>[];
    void hear() =>
        told.add((state.value as MediaPlaybackState$Active).position);
    state.addListener(hear);
    for (var ms = 0; ms < 1000; ms += 2) {
      player.voice.position += const Duration(milliseconds: 2);
      await tester.pump(const Duration(milliseconds: 2));
    }
    state.removeListener(hear);
    playback.dispose();
    expect(told.length, greaterThanOrEqualTo(60));
    for (final (index, at) in told.indexed.skip(1)) {
      expect((at - told[index]).inMilliseconds, inInclusiveRange(0, 18));
    }
  });

  test('closed with its chat, it leaves the item playing', () {
    playback.toggle(a);
    var told = 0;
    playback.stateOf(a).addListener(() => told++);
    playback.dispose();
    player.voice.pause();
    expect(told, 0);
    expect(player.voice.state.value.item, isNotNull);
  });

  test('a row starts a queue that goes on after its screen is gone', () async {
    final server = SoundServer([
      for (final id in [1, 2, 3]) SoundMessage.voice(id),
    ]);
    final screen = SoundChat(server)
      ..upsertMessages([...server.messages.values]);
    final playback = over(
      player,
      queueOf: (entry, _) => PlaybackSourceQueue(
        ChatHistoryQueueSource(
          start: entry,
          open: server.history,
          shown: screen,
          entriesOf: SoundMessage.entriesOf,
        ),
        policy: PlaybackQueuePolicy.$Android,
      ),
    )..toggle(a);
    playback.dispose();
    screen.dispose();
    await pumpEventQueue();
    player.voice.end();
    expect(player.voice.state.value.item!.key, voiceEntry(2).key);
    server.tell(SyncChatChanges(testChat, deleted: const {3}));
    await pumpEventQueue();
    expect(player.voice.queue.value!.contains(voiceEntry(3).key), isFalse);
    expect(server.open, 1);
    player.voice.close();
    await pumpEventQueue();
    expect(server.open, 0);
  });
}
