/// What a play of a chat's voice does to its "content opened" flag.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey, SoundKind;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import 'playback_entries.dart';

void main() {
  late FakeContentOpenedReport report;
  late List<(CachedChatId, int)> marked;

  setUp(() {
    report = FakeContentOpenedReport();
    marked = [];
  });

  ChatListenedSink sinkOf(
    ContentOpenedPolicy policy, {
    ChatPlaybackCopiesOf? copiesOf,
    Set<SoundKind>? kinds,
  }) {
    final opened = ContentOpened(
      policy: policy,
      mark: (chat, ids, at) async =>
          marked.addAll([for (final id in ids) (chat, id)]),
      report: report,
    );
    return kinds == null
        ? ChatListenedSink(opened, copiesOf: copiesOf)
        : ChatListenedSink(opened, copiesOf: copiesOf, kinds: kinds);
  }

  for (final (name, policy) in [
    ('android', ContentOpenedPolicy.android),
    ('iOS', ContentOpenedPolicy.ios),
    ('desktop', ContentOpenedPolicy.desktop),
    ('web', ContentOpenedPolicy.web),
  ]) {
    group('by the policy of $name', () {
      PlaybackListenedSinkContract.run(() {
        final entries = [voiceEntry(1), voiceEntry(2)];
        return PlaybackListenedSinkSubject(
          sink: sinkOf(policy),
          items: [for (final entry in entries) entry.toItem()!],
          listened: () => [
            for (final (_, ids) in report.calls)
              for (final id in ids)
                entries.firstWhere((it) => it.messageId == id).key,
          ],
        );
      });

      // The table of the moments (V-24).
      for (final moment in PlaybackMoment.values) {
        final counts = moment.index >= policy.moment.index;
        test(
          '${moment.name} ${counts ? 'counts' : 'does not count'}',
          () async {
            sinkOf(policy).reached(voiceEntry(1).toItem()!, moment);
            await pumpEventQueue();
            expect(report.calls, hasLength(counts ? 1 : 0));
          },
        );
      }
    });
  }

  void playThrough(ChatListenedSink sink, PlaybackItem item) {
    for (final moment in PlaybackMoment.values) {
      sink.reached(item, moment);
    }
  }

  test('a play sets the flag once and reports it once', () async {
    final sink = sinkOf(ContentOpenedPolicy.android);
    playThrough(sink, voiceEntry(4).toItem()!);
    playThrough(sink, voiceEntry(4).toItem()!);
    await pumpEventQueue();
    expect(marked, [(testChat, 4)]);
    expect(report.calls, hasLength(1));
  });

  test('the own message and an opened one report nothing', () async {
    final sink = sinkOf(ContentOpenedPolicy.android);
    playThrough(sink, voiceEntry(1, isIncoming: false).toItem()!);
    playThrough(sink, voiceEntry(2, isOpened: true).toItem()!);
    await pumpEventQueue();
    expect(marked, isEmpty);
    expect(report.calls, isEmpty);
  });

  test('music has no such flag, until a host says it does', () async {
    final song = ChatPlaybackEntry(
      chat: testChat,
      messageId: 6,
      item: MediaItemFixtures.audio(),
    ).toItem()!;
    playThrough(sinkOf(ContentOpenedPolicy.android), song);
    await pumpEventQueue();
    expect(report.calls, isEmpty);
    playThrough(
      sinkOf(ContentOpenedPolicy.android, kinds: {SoundKind.music}),
      song,
    );
    await pumpEventQueue();
    expect(report.calls, hasLength(1));
  });

  test('copies are opened too where the policy says so', () async {
    final sink = sinkOf(
      ContentOpenedPolicy.desktop,
      copiesOf: (entry) => [(chat: testChat, id: entry.messageId + 10)],
    );
    playThrough(sink, voiceEntry(1).toItem()!);
    await pumpEventQueue();
    expect(marked, [(testChat, 1), (testChat, 11)]);
  });

  test('what is of no chat is let be', () async {
    playThrough(
      sinkOf(ContentOpenedPolicy.android),
      const PlaybackItem(
        key: PlaybackItemKey('x', 'y'),
        kind: SoundKind.voiceMessage,
        media: MediaKey.remote('z'),
        mimeType: 'audio/ogg',
      ),
    );
    await pumpEventQueue();
    expect(report.calls, isEmpty);
  });
}
