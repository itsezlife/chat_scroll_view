/// A chat's history as the source of a player's queue: the voices and round
/// videos, or the music, beside one item, for as long as something plays.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import 'playback_chat.dart';
import 'playback_entries.dart';

void main() {
  ChatHistoryQueueSource sourceOf(
    SoundServer server,
    ChatPlaybackEntry start,
  ) => ChatHistoryQueueSource(
    start: start,
    open: server.history,
    entriesOf: SoundMessage.entriesOf,
  );

  List<int> idsOf(PlaybackPage page) => [
    for (final item in page.items) ChatPlaybackEntry.of(item)!.messageId,
  ];

  group('over a history the user changes', () {
    PlaybackQueueSourceContract.run(() async {
      final server = SoundServer([
        SoundMessage.voice(1),
        const SoundMessage(2),
        SoundMessage(3, [voiceEntry(3, id: 'a'), voiceEntry(3, id: 'b')]),
        for (final id in [70, 71, 300]) SoundMessage.voice(id),
      ]);
      final shown = SoundChat(server);
      final source = ChatHistoryQueueSource(
        start: voiceEntry(1),
        open: () => ChatPlaybackHistory(source: shown, onClose: () {}),
        entriesOf: SoundMessage.entriesOf,
      );
      addTearDown(shown.dispose);
      await source.page(
        const PlaybackPageRequest(towards: PlaybackEnd.newest, limit: 9),
      );
      return PlaybackQueueSourceSubject(
        source: source,
        items: [
          voiceEntry(1).toItem()!,
          voiceEntry(3, id: 'a').toItem()!,
          voiceEntry(3, id: 'b').toItem()!,
          for (final id in [70, 71, 300]) voiceEntry(id).toItem()!,
        ],
        add: () {
          shown.insertMessage(server.messages[301] = SoundMessage.voice(301));
          return voiceEntry(301).toItem()!;
        },
        remove: (key) {
          // One item of two goes with an edit.
          final kept = SoundMessage(3, [voiceEntry(3, id: 'a')]);
          server.messages[3] = kept;
          shown.updateMessage(kept);
        },
      );
    });
  });

  group('over a history the account changes', () {
    PlaybackQueueSourceContract.run(() async {
      final server = SoundServer([
        for (final id in [1, 5, 70, 71, 300]) SoundMessage.voice(id),
      ]);
      final source = sourceOf(server, voiceEntry(70));
      // The queue names only items it was given.
      await source.page(
        const PlaybackPageRequest(towards: PlaybackEnd.newest, limit: 9),
      );
      return PlaybackQueueSourceSubject(
        source: source,
        items: [
          for (final id in [1, 5, 70, 71, 300]) voiceEntry(id).toItem()!,
        ],
        add: () {
          server.messages[301] = SoundMessage.voice(301);
          server.tell(
            SyncChatChanges(testChat, upserted: const {301}, newestId: 301),
          );
          return voiceEntry(301).toItem()!;
        },
        remove: (key) {
          server.messages.remove(70);
          server.tell(SyncChatChanges(testChat, deleted: const {70}));
        },
      );
    });
  });

  Future<List<int>> newer(ChatHistoryQueueSource source, int from) async =>
      idsOf(
        await source.page(
          PlaybackPageRequest(
            from: voiceEntry(from).key,
            towards: PlaybackEnd.newest,
            limit: 9,
          ),
        ),
      );

  test('a voice does not lead to music, nor to what opens only once', () async {
    final server = SoundServer([
      SoundMessage.voice(1),
      SoundMessage(2, [
        ChatPlaybackEntry(
          chat: testChat,
          messageId: 2,
          item: MediaItemFixtures.audio(),
        ),
        ChatPlaybackEntry(
          chat: testChat,
          messageId: 2,
          item: MediaItemFixtures.voice(id: 'o', lifetime: MediaLifetime.once),
        ),
        ChatPlaybackEntry(
          chat: testChat,
          messageId: 2,
          item: MediaItemFixtures.round(),
        ),
      ]),
    ]);
    final page = await sourceOf(server, voiceEntry(1)).page(
      PlaybackPageRequest(
        from: voiceEntry(1).key,
        towards: PlaybackEnd.newest,
        limit: 9,
      ),
    );
    expect(page.items.single.key.id, '${MediaItemFixtures.round().id}');
    expect(page.isEnd, isTrue);
  });

  test('what never plays here cannot start it', () {
    final once = ChatPlaybackEntry(
      chat: testChat,
      messageId: 1,
      item: MediaItemFixtures.voice(lifetime: MediaLifetime.once),
    );
    expect(() => sourceOf(SoundServer([]), once), throwsArgumentError);
  });

  test(
    'the history is open while a queue hears it or asks, no longer',
    () async {
      final server = SoundServer([
        for (final id in [1, 2]) SoundMessage.voice(id),
      ]);
      final source = sourceOf(server, voiceEntry(1));
      expect(server.open, 0);
      void hear(PlaybackSourceChange _) {}
      source.addListener(hear);
      expect(server.open, 1);
      final page = newer(source, 1);
      source.removeListener(hear);
      expect(server.open, 1, reason: 'a page is being read');
      await page;
      expect(server.open, 0);
      expect(server.followers, isEmpty);
      expect(await newer(source, 1), [2]);
      expect(server.open, 0);
    },
  );

  test('a message opened on another device is told as listened to', () async {
    final server = SoundServer([
      for (final id in [1, 2]) SoundMessage.voice(id),
    ]);
    final source = sourceOf(server, voiceEntry(1));
    final told = <PlaybackSourceChange>[];
    source.addListener(told.add);
    await newer(source, 1);
    expect(told, isEmpty);
    server.tell(SyncChatChanges(testChat, opened: const {2: null, 77: null}));
    expect(
      told.single,
      isA<PlaybackSourceChange$Put>()
          .having((it) => it.item.key, 'key', voiceEntry(2).key)
          .having((it) => it.item.isListened, 'isListened', isTrue),
    );
  });

  test('a changed message that cannot be read is told of, and is with the next '
      'page', () async {
    final diagnostics = RecordingDiagnostics.install();
    final server = SoundServer([
      for (final id in [1, 2]) SoundMessage.voice(id),
    ]);
    final source = sourceOf(server, voiceEntry(1));
    source.addListener((_) {});
    await newer(source, 1);
    server
      ..messages[200] = SoundMessage.voice(200)
      ..failNext = Exception('no net')
      ..tell(SyncChatChanges(testChat, upserted: const {200}, newestId: 200));
    await pumpEventQueue();
    final event = diagnostics.whereOp(ChatPlaybackOp.changesUnread).single;
    expect(event.error, isException);
    expect(event.stackTrace, isNotNull);
    expect(event.fields, {'messages': 1});
  });

  test('a page that cannot be read fails, and the next can', () async {
    final server = SoundServer([
      for (final id in [1, 2]) SoundMessage.voice(id),
    ])..failNext = Exception('no net');
    final source = sourceOf(server, voiceEntry(1));
    await expectLater(newer(source, 1), throwsException);
    expect(server.open, 0);
    expect(await newer(source, 1), [2]);
  });

  test(
    'at hand is what the source holds beside the item, no gap crossed',
    () async {
      final server = SoundServer([
        for (final id in [1, 2, 4, 200]) SoundMessage.voice(id),
      ]);
      final shown = SoundChat(server)
        ..upsertMessages([
          for (final id in [1, 2]) server.messages[id]!,
        ]);
      addTearDown(shown.dispose);
      final source = ChatHistoryQueueSource(
        start: voiceEntry(1),
        open: () => ChatPlaybackHistory(source: shown, onClose: () {}),
        entriesOf: SoundMessage.entriesOf,
      );
      final page = await source.page(
        PlaybackPageRequest(
          from: voiceEntry(1).key,
          towards: PlaybackEnd.newest,
          limit: 9,
          onlyAtHand: true,
        ),
      );
      expect(idsOf(page), [2]);
      expect(page.isEnd, isFalse);
      expect(server.reads, isEmpty);
    },
  );

  group('over the source of a screen', () {
    late SoundServer server;
    late SoundChat shown;
    late ChatHistoryQueueSource source;
    late List<String> told;

    void open(ChatPlaybackEntry start, List<SoundMessage> messages) {
      server = SoundServer(messages);
      shown = SoundChat(server)..upsertMessages(messages);
      addTearDown(shown.dispose);
      told = [];
      source =
          ChatHistoryQueueSource(
            start: start,
            open: () => ChatPlaybackHistory(source: shown, onClose: () {}),
            entriesOf: SoundMessage.entriesOf,
          )..addListener(
            (change) => told.add(switch (change) {
              PlaybackSourceChange$Put(:final item) => 'put ${item.key.id}',
              PlaybackSourceChange$Removed(:final key) => 'removed ${key.id}',
            }),
          );
    }

    test('a removed message is told at once, once', () async {
      open(voiceEntry(1), [
        for (final id in [1, 2]) SoundMessage.voice(id),
      ]);
      await newer(source, 1);
      shown.removeMessages([2]);
      await pumpEventQueue();
      shown.finalizeRemoval(2);
      await pumpEventQueue();
      expect(told, ['removed item:voice-2']);
    });

    test('a message still being sent is in no page, and playing it is not '
        'ended by that', () async {
      final sending = SoundMessage(2, [
        voiceEntry(2, id: 'mine', isIncoming: false),
      ], 'client');
      open(voiceEntry(2, id: 'mine', isIncoming: false), [
        SoundMessage.voice(1),
        sending,
        SoundMessage(3, [voiceEntry(3, isIncoming: false)], 'other'),
      ]);
      final page = await source.page(
        const PlaybackPageRequest(towards: PlaybackEnd.newest, limit: 9),
      );
      expect(idsOf(page), [1, 2]);
      expect(told, isEmpty);
    });

    test('a message confirmed at another place stays in the queue', () async {
      open(voiceEntry(2, id: 'mine', isIncoming: false), [
        SoundMessage.voice(1),
        SoundMessage(2, [voiceEntry(2, id: 'mine', isIncoming: false)], 'c'),
      ]);
      shown.rebaseTail(order: ['c'], insert: [SoundMessage.voice(2)]);
      await pumpEventQueue();
      expect(told, unorderedEquals(['put item:mine', 'put item:voice-2']));
      expect(
        source.compare(
          voiceEntry(2).toItem()!,
          voiceEntry(2, id: 'mine').toItem()!,
        ),
        isNegative,
      );
    });
  });
}
