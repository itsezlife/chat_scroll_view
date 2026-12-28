/// One chat's reactions over a host's log: what a message shows while a
/// choice waits, what ends it, and who hears a denial.
///
/// **Seam:** [ChatReactions] over a [ChatReactionsHost] kept in memory; no
/// transport, no outbox.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

const _thumb = Reaction.emoji('👍');
const _heart = Reaction.emoji('❤️');
const _custom = Reaction.custom(ContentKey.document('9'));
const _me = UserId(1);

/// Row 5 shows the server's message 105; row 6 is still sending.
const _row = 5;
const _message = 105;
const _sending = 6;

void main() {
  late _Host host;
  late DateTime now;
  late ChatReactions reactions;
  late List<Map<Reaction, int>> shown;

  Map<Reaction, int> counts() => {
    for (final ReactionCount(:reaction, :count)
        in reactions.effectiveAt(_row).counts)
      reaction: count,
  };

  setUp(() {
    host = _Host();
    now = DateTime.utc(2026);
    reactions = ChatReactions(
      chat: const CachedChatId('c'),
      host: host,
      now: () => now,
    );
    addTearDown(reactions.dispose);
    shown = [];
    reactions.changes.addListener(() => shown.add(counts()));
  });

  test('a choice shows at once over the server\'s reactions and is sent as '
      'the whole set', () {
    host.server = MessageReactions(const [ReactionCount(_heart, count: 2)]);

    expect(
      reactions.react(_row, _heart, ReactionTrigger.chip),
      const ReactionTapResult.set([_heart]),
    );
    expect(shown, [
      {_heart: 3},
    ]);
    final (message, set, was) = host.sent.single;
    expect(message, _message);
    expect(set, [_heart]);
    expect(was, isEmpty);
    expect(host.server!.countOf(_heart)!.count, 2);
  });

  test('a message that takes none offers no strip and sends nothing', () {
    host.takesReactions = false;
    expect(
      reactions.stripAt(_row, setOrder: const [_heart, _thumb]).reactions,
      isEmpty,
    );
    expect(
      reactions.react(_row, _heart, ReactionTrigger.pick),
      isA<ReactionTapResult$Denied>(),
    );
    expect(host.sent, isEmpty);
  });

  test("the user's date on a choice stays from one read to the next; a later "
      'choice has its own', () {
    reactions.react(_row, _heart, ReactionTrigger.pick);
    final first = reactions.effectiveAt(_row);
    expect(first.recent.single.date, DateTime.utc(2026));

    now = DateTime.utc(2027);
    expect(reactions.effectiveAt(_row), first);

    reactions.react(_row, _thumb, ReactionTrigger.pick);
    expect(reactions.effectiveAt(_row).recent.single.date, DateTime.utc(2027));
  });

  test('a choice taken stays on the message until the server tells its own '
      'picture', () {
    reactions.react(_row, _heart, ReactionTrigger.pick);
    reactions.taken(host.end());
    expect(shown, [
      {_heart: 1},
      {_heart: 1},
    ], reason: 'the chip never blinks');
    expect(host.server!.own, [_heart]);

    host.server = MessageReactions(const [
      ReactionCount(_heart, count: 4, chosenOrder: 0),
    ]);
    expect(counts(), {_heart: 4});
  });

  test('a choice made while one is on its way stays over what was taken', () {
    reactions.react(_row, _heart, ReactionTrigger.pick);
    final first = host.waiting!;
    reactions.react(_row, _thumb, ReactionTrigger.pick);

    reactions.taken(first);
    expect(counts(), {_thumb: 1});
  });

  for (final denial in ReactionDenial.values) {
    test('refused by the rules (${denial.name}): the server\'s reactions '
        'again, the user told once, then the rules read', () {
      host.server = MessageReactions(const [ReactionCount(_heart, count: 2)]);
      reactions.react(_row, _thumb, ReactionTrigger.pick);

      reactions.refused(host.end(), denial: denial);
      expect(shown.last, {_heart: 2});
      expect(host.heard, [denial, 'rules refused']);
    });
  }

  test('refused for another reason, or dropped: back without a word', () {
    reactions.react(_row, _heart, ReactionTrigger.pick);
    reactions.refused(host.end());
    expect(shown.last, isEmpty);
    expect(host.heard, isEmpty);
  });

  test('a choice the rules deny is told and not sent', () {
    for (final (rules, reaction, denial) in [
      (
        const ReactionRules(mode: ReactionsMode.none()),
        _heart,
        ReactionDenial.off,
      ),
      (const ReactionRules(canReact: false), _heart, ReactionDenial.notAllowed),
      (
        ReactionRules(mode: ReactionsMode.list(const [_thumb])),
        _heart,
        ReactionDenial.notInChatList,
      ),
      (
        const ReactionRules(customAvailable: false),
        _custom,
        ReactionDenial.customUnavailable,
      ),
    ]) {
      host
        ..rules = rules
        ..heard.clear();
      expect(
        reactions.resultOfPick(_row, reaction),
        ReactionTapResult.denied(denial),
      );
      expect(host.heard, isEmpty, reason: 'asking tells nothing');

      reactions.react(_row, reaction, ReactionTrigger.pick);
      expect(host.heard, [denial]);
    }
    expect(host.sent, isEmpty);
    expect(shown, isEmpty);
  });

  test('a message the server does not store takes and shows nothing', () {
    host.server = MessageReactions(const [ReactionCount(_heart, count: 2)]);
    expect(
      reactions.react(_sending, _heart, ReactionTrigger.pick),
      const ReactionTapResult.unchanged(),
    );
    expect(reactions.effectiveAt(_sending), MessageReactions.none);
    expect(reactions.reactorsAt(_sending, kind: ChatKind.group), isNull);
    expect(host.sent, isEmpty);
  });

  test("the quick reaction is the user's, else the first the chat offers, "
      'none with reactions off', () {
    const order = [_heart, _thumb];
    Reaction? quick([Reaction? preferred]) =>
        reactions.quickReaction(preferred, setOrder: order);

    expect((quick(), quick(_thumb)), (_heart, _thumb));
    host.rules = ReactionRules(mode: ReactionsMode.list(const [_thumb]));
    expect(quick(), _thumb);
    host.rules = const ReactionRules(mode: ReactionsMode.none());
    expect(quick(_thumb), isNull);
  });
}

final class _Host implements ChatReactionsHost {
  MessageReactions? server;
  PendingReactions? waiting;
  final List<(int, List<Reaction>, List<Reaction>)> sent = [];

  /// The denials told, and the word that the rules are behind.
  final List<Object> heard = [];

  /// The waiting choice, which waits no more.
  PendingReactions end() {
    final choice = waiting!;
    waiting = null;
    return choice;
  }

  @override
  ReactionRules rules = const ReactionRules();

  @override
  UserId get me => _me;

  @override
  final ReactorsSource reactors = FakeReactorsSource(const {});

  bool takesReactions = true;

  @override
  bool takesReactionsAt(int id) => takesReactions;

  @override
  int? serverIdAt(int id) => id == _row ? _message : null;

  @override
  MessageReactions? serverReactionsAt(int id) => server;

  @override
  PendingReactions? pendingOf(int message) => waiting;

  @override
  void send(int message, List<Reaction> set, {required List<Reaction> was}) {
    sent.add((message, set, was));
    waiting = PendingReactions(id: sent.length, message: message, set: set);
  }

  @override
  void keep(
    int message,
    MessageReactions Function(MessageReactions? server) taken,
  ) => server = taken(server);

  @override
  void onDenied(ReactionDenial denial) => heard.add(denial);

  @override
  void onRulesRefused() => heard.add('rules refused');
}
