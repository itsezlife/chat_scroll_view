import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A row of the chat: outgoing while [clientMessageId] is set.
final class _Row implements IChatMessage {
  _Row(this.id, [this.clientMessageId]);

  @override
  final int id;

  final ClientMessageId? clientMessageId;

  String get label => clientMessageId ?? 'server-$id';

  @override
  String get sender => clientMessageId == null ? 'peer' : 'me';

  @override
  DateTime get createdAt => DateTime.utc(2026);

  @override
  DateTime get updatedAt => DateTime.utc(2026);
}

/// Confirmed history `0 … historyCount-1`, rows matched by client message id.
final class _Chat extends ChatDataSource {
  _Chat(int historyCount) {
    upsertMessages([for (var id = 0; id < historyCount; id++) _Row(id)]);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: historyCount - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
    identityOf = (message) => switch (message) {
      _Row(:final clientMessageId?) => clientMessageId,
      _ => null,
    };
  }

  String? labelAt(int id) => switch (getMessage(id)) {
    _Row(:final label) => label,
    _ => null,
  };

  List<String?> labels(int from, int to) => [
    for (var id = from; id <= to; id++) labelAt(id),
  ];

  /// What a range fetch returns, by id.
  final Map<int, IChatMessage> serve = {};

  /// The rows every rebase moved, from its mutation, since [startCounting].
  final Map<int, int> moves = {};

  void startCounting() => addMutationListener((mutation) {
    if (mutation case RebaseTailMutation(:final moved)) moves.addAll(moved);
  });

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => [for (var id = fromId; id <= toId; id++) ?serve[id]];
}

const double _rowHeight = 60;

Widget _view(ChatDataSource chat, ChatScrollController controller) =>
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 400,
            height: 600,
            child: ChatScrollView(
              dataSource: chat,
              controller: controller,
              isSelfMessage: (message) => message.sender == 'me',
              messageBuilder: (context, id, message, status, runLayout) =>
                  SizedBox(
                    height: _rowHeight,
                    child: Text(switch (message) {
                      _Row(:final label) => label,
                      _ => 'shimmer',
                    }),
                  ),
            ),
          ),
        ),
      ),
    );

void main() {
  for (final (name, create) in <(String, OutgoingIdStrategy Function(_Chat))>[
    (
      'SequentialServerIds',
      (chat) => SequentialServerIds(
        chatId: const ChatId('c1'),
        tail: OutgoingTailTarget.of(chat),
      ),
    ),
    (
      'LocalIds',
      (chat) => LocalIds(
        chatId: const ChatId('c1'),
        tail: OutgoingTailTarget.of(chat),
      ),
    ),
  ]) {
    group('$name over a ChatDataSource', () {
      late _Chat chat;
      late OutgoingIdStrategy strategy;

      setUp(() {
        chat = _Chat(20);
        strategy = create(chat);
      });

      tearDown(() => chat.dispose());

      void allocate(String id) => strategy.allocate(
        ClientMessageId(id),
        (p) => _Row(p, ClientMessageId(id)),
      );

      test('rows a range fetch routes before the tail move the strategy '
          'with them', () {
        allocate('a');
        allocate('b');

        // What the data source does with rows a fetch returns inside the
        // tail.
        chat.rebaseTail(order: ['a', 'b'], insert: [_Row(20)]);
        strategy.sync();

        expect(chat.labels(20, 22), ['server-20', 'a', 'b']);
        expect(strategy.tip, 20);
        expect(strategy.positionOf(const ClientMessageId('a')), 21);
        allocate('c');
        expect(chat.labels(21, 23), ['a', 'b', 'c']);
      });

      test('rows take tip+1 … tip+k and every move lands in the rows', () {
        if (name != 'SequentialServerIds') return;
        allocate('a');
        allocate('b');
        allocate('c');
        expect(chat.labels(19, 22), ['server-19', 'a', 'b', 'c']);

        strategy.incoming([_Row(20)]);
        expect(chat.labels(20, 23), ['server-20', 'a', 'b', 'c']);
        expect(chat.newestKnownId, 23);

        strategy.retry(
          const ClientMessageId('a'),
          (p) => _Row(p, const ClientMessageId('a')),
        );
        expect(chat.labels(21, 23), ['b', 'c', 'a']);
        for (final id in ['b', 'c', 'a']) {
          expect(chat.labelAt(strategy.positionOf(ClientMessageId(id))!), id);
        }

        final confirmed = strategy.confirm(const ClientMessageId('c'))!;
        chat.updateMessage(_Row(confirmed));
        expect(confirmed, 21);
        expect(strategy.tip, 21);
        expect(chat.labels(21, 23), ['server-21', 'b', 'a']);

        strategy.remove(const ClientMessageId('b'));
        expect(chat.labels(21, 23), ['server-21', 'a', null]);
        expect(chat.newestKnownId, 22);
        expect(strategy.positionOf(const ClientMessageId('a')), 22);
        allocate('d');
        expect(chat.labels(22, 24), ['a', 'd', null]);
      });

      test('one data notification per move', () {
        allocate('a');
        allocate('b');
        var notifications = 0;
        chat.addDataListener(() => notifications++);

        strategy.incoming([_Row(20)]);

        expect(notifications, 1);
      });

      test('the data source refuses nothing the strategy asks', () {
        final diagnostics = RecordingDiagnostics.install();
        allocate('a');
        allocate('b');
        strategy
          ..incoming([_Row(20), _Row(21)])
          ..retry(
            const ClientMessageId('a'),
            (p) => _Row(p, const ClientMessageId('a')),
          )
          ..remove(const ClientMessageId('b'));
        allocate('c');
        strategy.confirm(const ClientMessageId('c'));

        expect(diagnostics.whereOp(ChatRebaseOp.orderRejected), isEmpty);
      });
    });
  }

  group('LocalIds over a ChatDataSource: a failed message stays in place', () {
    late _Chat chat;
    late LocalIds strategy;

    setUp(() {
      chat = _Chat(20);
      strategy = LocalIds(
        chatId: const ChatId('c1'),
        tail: OutgoingTailTarget.of(chat),
      );
    });

    tearDown(() => chat.dispose());

    int allocate(String id) => strategy.allocate(
      ClientMessageId(id),
      (p) => _Row(p, ClientMessageId(id)),
    );

    void confirm(String id) {
      final at = strategy.confirm(ClientMessageId(id))!;
      chat.updateMessage(_Row(at));
    }

    test('it stays at its id across later confirmed sends, an incoming '
        'message and a range fetch; nothing moves', () async {
      final diagnostics = RecordingDiagnostics.install();
      allocate('f');
      strategy.fail(const ClientMessageId('f'));
      chat.startCounting();

      for (final id in ['n1', 'n2']) {
        allocate(id);
        confirm(id);
      }
      // A peer's message, numbered by the host from the strategy.
      chat.insertMessage(_Row(strategy.nextIncomingId));
      allocate('n3');
      // A range fetch over the chunk claims a message at the held id.
      chat
        ..serve[20] = _Row(20)
        ..invalidate();
      // What the viewport's poll does for the chunk on screen.
      // ignore: invalid_use_of_internal_member
      chat.requestChunks(0, 0);
      await pumpEventQueue();

      expect(chat.labels(20, 24), [
        'f',
        'server-21',
        'server-22',
        'server-23',
        'n3',
      ]);
      expect(chat.isHeld(20), isTrue);
      expect(chat.moves, isEmpty, reason: 'no rebase moved a row');
      expect(diagnostics.whereOp(ChatRebaseOp.orderRejected), isEmpty);
    });

    test('a retry removes it, its id left a hole, and adds it at the end', () {
      allocate('f');
      strategy.fail(const ClientMessageId('f'));
      allocate('n');
      confirm('n');

      final at = strategy.retry(
        const ClientMessageId('f'),
        (p) => _Row(p, const ClientMessageId('f')),
      );

      expect(at, 22);
      expect(chat.pendingRemovalIds, {20});
      expect(chat.labels(20, 22), [null, 'server-21', 'f']);
      expect(chat.isHeld(20), isFalse);
      expect(strategy.positionOf(const ClientMessageId('f')), 22);
    });

    test('a delete removes it and nothing shifts', () {
      allocate('f');
      strategy.fail(const ClientMessageId('f'));
      allocate('n');
      confirm('n');
      allocate('m');

      expect(strategy.remove(const ClientMessageId('f')), isTrue);

      expect(chat.pendingRemovalIds, {20});
      expect(chat.labels(21, 22), ['server-21', 'm']);
      expect(strategy.positionOf(const ClientMessageId('m')), 22);
    });
  });

  group('an allocation never asks for a reorder (device report)', () {
    // The report: with a failed row in the tail and rows put after it
    // without the strategy, the next send's placement asked the data source
    // for a reorder it refused (`notProvisional`).
    for (final (name, create) in <(String, OutgoingIdStrategy Function(_Chat))>[
      (
        'SequentialServerIds',
        (chat) => SequentialServerIds(
          chatId: const ChatId('c1'),
          tail: OutgoingTailTarget.of(chat),
        ),
      ),
      (
        'LocalIds',
        (chat) => LocalIds(
          chatId: const ChatId('c1'),
          tail: OutgoingTailTarget.of(chat),
        ),
      ),
    ]) {
      test(name, () {
        final diagnostics = RecordingDiagnostics.install();
        final chat = _Chat(20);
        addTearDown(chat.dispose);
        final strategy = create(chat);
        void allocate(String id) => strategy.allocate(
          ClientMessageId(id),
          (p) => _Row(p, ClientMessageId(id)),
        );
        allocate('failed');
        allocate('sent');
        strategy.fail(const ClientMessageId('failed'));
        final at = strategy.confirm(const ClientMessageId('sent'))!;
        chat.updateMessage(_Row(at));
        // A delivery the host appended past the rows (not through the
        // strategy), so the rows the strategy knows are no longer the newest.
        chat.insertMessage(_Row(chat.nextInsertId));

        allocate('next');

        expect(diagnostics.whereOp(ChatRebaseOp.orderRejected), isEmpty);
        final next = strategy.positionOf(const ClientMessageId('next'))!;
        expect(chat.labelAt(next), 'next');
        expect(next, chat.newestKnownId);
        final failed = strategy.positionOf(const ClientMessageId('failed'))!;
        expect(chat.labelAt(failed), 'failed');
      });
    }
  });

  group('an incoming message during an upload', () {
    testWidgets('at the tail: the outgoing row keeps its place, the incoming '
        'row appears above it', (tester) async {
      final chat = _Chat(20);
      final strategy = SequentialServerIds(
        chatId: const ChatId('c1'),
        tail: OutgoingTailTarget.of(chat),
      );
      final controller = ChatScrollController()..jumpTo(19);
      addTearDown(controller.dispose);
      addTearDown(chat.dispose);
      await tester.pumpWidget(_view(chat, controller));
      await tester.pump();
      strategy.allocate(
        const ClientMessageId('out'),
        (position) => _Row(position, const ClientMessageId('out')),
      );
      await tester.pumpAndSettle();
      expect(controller.isAtTail.value, isTrue);
      final outTop = tester.getTopLeft(find.text('out')).dy;

      expect(strategy.incoming([_Row(20)]), isTrue);
      await tester.pump();

      expect(tester.getTopLeft(find.text('out')).dy, outTop);
      expect(tester.getTopLeft(find.text('server-20')).dy, outTop - _rowHeight);
      expect(controller.isAtTail.value, isTrue);
      expect(strategy.positionOf(const ClientMessageId('out')), 21);
    });

    testWidgets('scrolled up: the reader stays where they are', (tester) async {
      final chat = _Chat(60);
      final strategy = SequentialServerIds(
        chatId: const ChatId('c1'),
        tail: OutgoingTailTarget.of(chat),
      );
      final controller = ChatScrollController()..jumpTo(59);
      addTearDown(controller.dispose);
      addTearDown(chat.dispose);
      await tester.pumpWidget(_view(chat, controller));
      await tester.pump();
      strategy.allocate(
        const ClientMessageId('out'),
        (position) => _Row(position, const ClientMessageId('out')),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ChatScrollView), const Offset(0, 900));
      await tester.pumpAndSettle();
      expect(controller.isAtTail.value, isFalse);
      final probe = find.textContaining('server-').first;
      final label = (tester.widget(probe) as Text).data!;
      final probeTop = tester.getTopLeft(find.text(label)).dy;

      strategy.incoming([_Row(60)]);
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      expect(controller.isAnimating, isFalse);
      expect(controller.isAtTail.value, isFalse);
      expect(tester.getTopLeft(find.text(label)).dy, probeTop);
      expect(strategy.positionOf(const ClientMessageId('out')), 61);
    });
  });
}
