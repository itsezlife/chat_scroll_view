import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  const chat = CachedChatId('chat.a');
  const other = CachedChatId('chat.b');
  const voice = (chat: chat, id: 5);
  const copy = (chat: other, id: 8);

  late FakeContentOpenedReport report;
  late List<(CachedChatId, Set<int>)> marked;
  late List<DateTime> markedAt;
  Exception? markFailure;

  setUp(() {
    report = FakeContentOpenedReport();
    marked = [];
    markedAt = [];
    markFailure = null;
  });

  ContentOpened opening(ContentOpenedPolicy policy) => ContentOpened(
    policy: policy,
    mark: (chat, ids, at) async {
      if (markFailure case final failure?) throw failure;
      marked.add((chat, ids));
      markedAt.add(at);
    },
    report: report,
    now: () => DateTime.utc(2026, 1, 1, 12),
  );

  Set<OpenedMessage> flat(List<(CachedChatId, Set<int>)> calls) => {
    for (final (chat, ids) in calls)
      for (final id in ids) (chat: chat, id: id),
  };

  test('it is marked with the time it was opened at', () async {
    await opening(
      ContentOpenedPolicy.android,
    ).reached(ContentOpenedMoment.asked, voice, incoming: true, opened: false);
    expect(markedAt, [DateTime.utc(2026, 1, 1, 12)]);
  });

  group('V-24, P-30 and P-31: when it is sent, and when it is shown', () {
    const asked = ContentOpenedMoment.asked;
    const playing = ContentOpenedMoment.playing;
    const progressed = ContentOpenedMoment.progressed;
    // The preset, the moment it is sent at, whether it is shown at once,
    // and whether a copy of the media goes with it.
    const table =
        <
          (
            String,
            ContentOpenedPolicy, {
            ContentOpenedMoment sent,
            bool shown,
            bool copies,
          })
        >[
          (
            'android',
            ContentOpenedPolicy.android,
            sent: asked,
            shown: true,
            copies: false,
          ),
          (
            'ios',
            ContentOpenedPolicy.ios,
            sent: playing,
            shown: true,
            copies: false,
          ),
          (
            'desktop',
            ContentOpenedPolicy.desktop,
            sent: playing,
            shown: true,
            copies: true,
          ),
          (
            'web',
            ContentOpenedPolicy.web,
            sent: progressed,
            shown: false,
            copies: false,
          ),
        ];
    for (final (name, policy, :sent, :shown, :copies) in table) {
      test(name, () async {
        final opened = opening(policy);
        ContentOpenedMoment? sentAt;
        for (final moment in ContentOpenedMoment.values) {
          await opened.reached(
            moment,
            voice,
            incoming: true,
            opened: false,
            copies: const [copy],
          );
          if (report.calls.isNotEmpty) sentAt ??= moment;
        }

        final expected = {voice, if (copies) copy};
        expect(sentAt, sent);
        expect(flat(report.calls), expected);
        expect(report.calls, hasLength(expected.length), reason: 'once');
        expect(flat(marked), shown ? expected : isEmpty);
      });
    }

    test('neither an own message nor one opened already', () async {
      for (final (_, policy, sent: _, shown: _, copies: _) in table) {
        final opened = opening(policy);
        await opened.reached(progressed, voice, incoming: false, opened: false);
        await opened.reached(progressed, voice, incoming: true, opened: true);
      }
      expect(report.calls, isEmpty);
      expect(marked, isEmpty);
    });
  });

  test("a host's own policy needs no preset", () async {
    const own = ContentOpenedPolicy(
      moment: ContentOpenedMoment.asked,
      showsAtOnce: false,
      opensCopies: true,
    );
    await opening(own).reached(
      ContentOpenedMoment.asked,
      voice,
      incoming: true,
      opened: false,
      copies: const [copy],
    );
    expect(flat(report.calls), {voice, copy});
    expect(marked, isEmpty);
  });

  test('a flag that cannot be written is still reported', () async {
    final events = RecordingDiagnostics.install();
    markFailure = Exception('storage');

    await opening(
      ContentOpenedPolicy.android,
    ).reached(ContentOpenedMoment.asked, voice, incoming: true, opened: false);

    expect(flat(report.calls), {voice});
    expect(events.whereOp(ContentOpenedOp.markFailed), hasLength(1));
  });

  test('a report that could not be kept is told by the next play', () async {
    final events = RecordingDiagnostics.install();
    final opened = opening(ContentOpenedPolicy.android);
    Future<void> play() => opened.reached(
      ContentOpenedMoment.asked,
      voice,
      incoming: true,
      opened: false,
    );
    report.failure = Exception('full');
    await play();
    expect(events.whereOp(ContentOpenedOp.reportFailed), hasLength(1));

    report.failure = null;
    await play();
    await play();

    expect(report.calls, hasLength(1));
  });
}
