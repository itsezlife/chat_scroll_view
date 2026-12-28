/// A host's own list (shared media, search results) as a queue's source.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import 'playback_entries.dart';

void main() {
  List<ChatPlaybackEntry> voices(List<int> ids) => [
    for (final id in ids) voiceEntry(id),
  ];

  ChatListQueueSource sourceOf(ChatPlaybackList list) =>
      ChatListQueueSource(list, slot: PlaybackSlotKind.voice);

  List<int> idsOf(PlaybackPage page) => [
    for (final item in page.items) ChatPlaybackEntry.of(item)!.messageId,
  ];

  PlaybackPageRequest from(
    int id,
    PlaybackEnd towards, {
    bool onlyAtHand = false,
  }) => PlaybackPageRequest(
    from: voiceEntry(id).key,
    towards: towards,
    limit: 2,
    onlyAtHand: onlyAtHand,
  );

  // The ids are no order: a search may rank messages of several chats.
  const ids = [40, 7, 12, 3, 25];

  group('loaded whole', () {
    PlaybackQueueSourceContract.run(() {
      final list = FakeChatPlaybackList(voices(ids));
      addTearDown(list.dispose);
      return PlaybackQueueSourceSubject(
        source: sourceOf(list),
        items: [for (final entry in voices(ids)) entry.toItem()!],
        add: () {
          list.entries = [...list.entries, voiceEntry(1)];
          return voiceEntry(1).toItem()!;
        },
        remove: (key) => list.entries = [
          for (final entry in list.entries)
            if (entry.key != key) entry,
        ],
      );
    });
  });

  test('asks the list for more only past what it has', () async {
    final list = FakeChatPlaybackList(
      voices([7, 12, 3]),
      newer: [
        voices([25]),
      ],
    );
    addTearDown(list.dispose);
    final source = sourceOf(list);
    expect(idsOf(await source.page(from(7, PlaybackEnd.newest))), [12, 3]);
    expect(list.loads, isEmpty);
    final atHand = await source.page(
      from(3, PlaybackEnd.newest, onlyAtHand: true),
    );
    expect(atHand.items, isEmpty);
    expect(atHand.isEnd, isFalse);
    expect(list.loads, isEmpty);
    final more = await source.page(from(3, PlaybackEnd.newest));
    expect(idsOf(more), [25]);
    expect(more.isEnd, isTrue);
    expect(list.loads, [PlaybackEnd.newest]);
  });

  test('a page with nothing of the slot in it leads to the next', () async {
    ChatPlaybackEntry song(int id) => ChatPlaybackEntry(
      chat: testChat,
      messageId: id,
      item: MediaItemFixtures.audio(id: 'song-$id'),
    );
    final list = FakeChatPlaybackList(
      voices([7]),
      older: [
        [song(1), song(2)],
        voices([5]),
      ],
    );
    addTearDown(list.dispose);
    final page = await sourceOf(list).page(from(7, PlaybackEnd.oldest));
    expect(idsOf(page), [5]);
    expect(page.isEnd, isTrue);
  });

  test('a load that fails fails the page', () async {
    final list = FakeChatPlaybackList(
      voices([7]),
      newer: [
        voices([8]),
      ],
    )..failNext = Exception('no net');
    addTearDown(list.dispose);
    final source = sourceOf(list);
    await expectLater(
      source.page(from(7, PlaybackEnd.newest)),
      throwsException,
    );
    expect(idsOf(await source.page(from(7, PlaybackEnd.newest))), [8]);
  });

  test('a page loaded for the queue is no news to it', () async {
    final list = FakeChatPlaybackList(
      voices([7]),
      newer: [
        voices([8, 9]),
      ],
    );
    addTearDown(list.dispose);
    final told = <PlaybackSourceChange>[];
    final source = sourceOf(list)..addListener(told.add);
    await source.page(from(7, PlaybackEnd.newest));
    expect(told, isEmpty);
  });

  test('the list is heard while the queue hears it, no longer', () {
    final list = FakeChatPlaybackList(voices([7]));
    addTearDown(list.dispose);
    void hear(PlaybackSourceChange _) {}
    final source = sourceOf(list)..addListener(hear);
    expect(list.isHeard, isTrue);
    source.removeListener(hear);
    expect(list.isHeard, isFalse);
  });
}
