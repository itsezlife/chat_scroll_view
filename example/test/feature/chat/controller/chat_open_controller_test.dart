/// Opening a chat as a process: its states, its grace, what fails it, and
/// what it keeps of a chat nobody shows yet.
///
/// **Seam:** `ChatOpenController` over a repository the test answers and the
/// app's outbox over an in-process server. Every wait is fake time.
library;

import 'dart:async';

import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_open_position.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const ChatId _chat = ChatId('c1');
const int _history = 5;

final class _Signal extends ChangeNotifier {
  void fire() => notifyListeners();
  bool get isHeard => hasListeners;
}

/// Answers each open when the test completes it.
final class _Chats implements ChatRepository {
  final List<Completer<OpenedChat>> asked = [];

  /// What the next open answers instead: a read the app began before.
  Future<OpenedChat>? shared;

  @override
  Future<OpenedChat> open(
    ChatId chatId, {
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
  }) {
    if (shared case final shared?) return shared;
    final answer = Completer<OpenedChat>();
    asked.add(answer);
    return answer.future;
  }
}

/// The rows the chat opens at, read when the test lets them.
final class _Window implements ChatOpenWindowSource {
  _Window({this.gate, this.error});

  final Future<void>? gate;
  final Error? error;
  int reads = 0;

  @override
  Future<List<IChatMessage>> openWindow(int fromId, int toId) async {
    reads++;
    await gate;
    if (error case final error?) throw error;
    return const [];
  }
}

/// One controller and what it stands on, made inside the fake time.
final class _Rig {
  _Rig() {
    outbox = TestOutbox.over(transfers, server: server);
    controller = ChatOpenController(
      chatId: _chat,
      chats: chats,
      outbox: outbox.chat(_chat),
      warmPreviews: (_) async => 0,
    )..addListener(() => states.add(controller.state));
  }

  final FakeOutboxTransfers transfers = FakeOutboxTransfers();
  final ChatServer$Fake server = ChatServer$Fake(
    seed: TestAccount.seed,
    peerDelay: Duration.zero,
  );
  final GeneratedChatDataSource source = GeneratedChatDataSource(
    messageCount: _history,
  );
  final _Chats chats = _Chats();
  final _Signal readElsewhere = _Signal();
  final _Signal historyStale = _Signal();
  late final AppOutbox outbox;
  late final ChatOpenController controller;
  final List<ChatOpenState> states = [];

  /// The chat as its repository answers it, bound to the outbox.
  OpenedChat opened({ChatOpenWindowSource window = ChatOpenWindowSource.none}) {
    final chat = outbox.chat(_chat);
    unawaited(chat.bind(source).restore());
    return OpenedChat(
      chatId: _chat,
      source: source,
      outbox: chat,
      facts: ValueNotifier(const ChatFactsState.loading(ChatFacts())),
      rights: ValueNotifier(const ChatRights()),
      readMark: null,
      position: const ChatOpenPosition.message(
        anchor: 1,
        alignment: 0,
        unreadBoundary: null,
      ),
      centerBand: null,
      draft: null,
      window: window,
      outlivesLaunch: false,
      followsAccount: false,
      sendsReadMarks: false,
      readElsewhere: readElsewhere,
      historyStale: historyStale,
    );
  }

  /// Puts the chat's rows in its source, as an earlier visit left them.
  void loadRows(FakeAsync time) {
    unawaited(
      source
          .fetchRange(fromId: 0, toId: _history - 1)
          .then(source.upsertMessages),
    );
    time.flushMicrotasks();
  }

  void dispose() {
    if (!controller.isDisposed) controller.dispose();
    unawaited(outbox.dispose());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void run(String name, void Function(FakeAsync time, _Rig rig) body) =>
      test(name, () {
        fakeAsync((time) {
          final rig = _Rig();
          body(time, rig);
          rig.dispose();
          time.flushMicrotasks();
        });
      });

  run('opens with the chat, never long when it is ready within the '
      'grace', (time, rig) {
    unawaited(rig.controller.open());
    time.elapse(const Duration(milliseconds: 599));
    final chat = rig.opened();
    rig.chats.asked.single.complete(chat);
    time.elapse(const Duration(seconds: 2));

    expect(rig.controller.state, isA<ChatOpenState$Opened>());
    expect((rig.controller.state as ChatOpenState$Opened).chat, same(chat));
    expect(
      rig.states.whereType<ChatOpenState$Opening>().map((s) => s.isLong),
      everyElement(isFalse),
    );
  });

  run('an open that outlasts the grace is long, and opens all the '
      'same', (time, rig) {
    unawaited(rig.controller.open());
    time.elapse(const Duration(milliseconds: 599));
    expect(
      rig.controller.state,
      isA<ChatOpenState$Opening>().having((s) => s.isLong, 'isLong', isFalse),
    );
    time.elapse(const Duration(milliseconds: 1));
    expect(
      rig.controller.state,
      isA<ChatOpenState$Opening>().having((s) => s.isLong, 'isLong', isTrue),
    );

    rig.chats.asked.single.complete(rig.opened());
    time.flushMicrotasks();
    expect(rig.controller.state.isOpened, isTrue);
  });

  run('waits for the rows it opens at, but not past their '
      'deadline', (time, rig) {
    final window = _Window(gate: Completer<void>().future);
    unawaited(rig.controller.open());
    rig.chats.asked.single.complete(rig.opened(window: window));
    time.elapse(const Duration(milliseconds: 249));
    expect(window.reads, 1);
    expect(rig.controller.state.isOpening, isTrue);

    time.elapse(const Duration(milliseconds: 1));
    expect(rig.controller.state.isOpened, isTrue);
  });

  run('rows that cannot be read do not fail the open', (time, rig) {
    unawaited(rig.controller.open());
    rig.chats.asked.single.complete(
      rig.opened(window: _Window(error: StateError('disk'))),
    );
    time.flushMicrotasks();
    expect(rig.controller.state.isOpened, isTrue);
  });

  run('a chat that cannot be read fails with its error, and opens when asked '
      'again, its grace anew', (time, rig) {
    final refused = StateError('refused');
    unawaited(rig.controller.open());
    time.elapse(const Duration(seconds: 1));
    rig.chats.asked.single.completeError(refused);
    time.flushMicrotasks();
    expect(
      rig.controller.state,
      isA<ChatOpenState$Failed>().having((s) => s.error, 'error', refused),
    );
    time.elapse(const Duration(seconds: 5));
    expect(rig.controller.state.isFailed, isTrue);

    unawaited(rig.controller.open());
    expect(
      rig.controller.state,
      isA<ChatOpenState$Opening>().having((s) => s.isLong, 'isLong', isFalse),
    );
    rig.chats.asked.last.complete(rig.opened());
    time.flushMicrotasks();
    expect(rig.controller.state.isOpened, isTrue);
  });

  run('a burst of retries opens once, and an opened chat is not opened '
      'again', (time, rig) {
    unawaited(rig.controller.open());
    rig.chats.asked.single.completeError(StateError('refused'));
    time.flushMicrotasks();

    for (var i = 0; i < 5; i++) {
      unawaited(rig.controller.open());
    }
    time.flushMicrotasks();
    expect(rig.chats.asked, hasLength(2));

    rig.chats.asked.last.complete(rig.opened());
    time.flushMicrotasks();
    unawaited(rig.controller.open());
    time.flushMicrotasks();
    expect(rig.chats.asked, hasLength(2));
    expect(rig.controller.state.isOpened, isTrue);
  });

  run('a failure that began before the open fails it, and never leaves it '
      'opening', (time, rig) {
    final shared = Completer<OpenedChat>();
    rig.chats.shared = shared.future;
    unawaited(rig.controller.open());
    time.flushMicrotasks();
    shared.completeError(StateError('signed out'));
    time.flushMicrotasks();
    expect(rig.controller.state.isFailed, isTrue);
  });

  run('left while the chat is read, it shows nothing and reads no '
      'rows', (time, rig) {
    final window = _Window();
    unawaited(rig.controller.open());
    final told = rig.states.length;
    rig.controller.dispose();
    rig.chats.asked.single.complete(rig.opened(window: window));
    time.elapse(const Duration(seconds: 2));

    expect(rig.states, hasLength(told));
    expect(window.reads, 0);
    expect(rig.readElsewhere.isHeard, isFalse);
  });

  run('left while its rows are read, it hears nothing more', (time, rig) {
    final gate = Completer<void>();
    unawaited(rig.controller.open());
    rig.chats.asked.single.complete(
      rig.opened(window: _Window(gate: gate.future)),
    );
    time.flushMicrotasks();
    expect(rig.readElsewhere.isHeard, isTrue);
    final told = rig.states.length;

    rig.controller.dispose();
    expect(rig.readElsewhere.isHeard, isFalse);
    expect(rig.historyStale.isHeard, isFalse);
    gate.complete();
    time.elapse(const Duration(seconds: 2));
    expect(rig.states, hasLength(told));
  });

  group('what happens in the chat meanwhile', () {
    ChatOpenMissed missedOf(_Rig rig) =>
        (rig.controller.state as ChatOpenState$Opened).missed;

    run('a refused edit comes with the chat, one before a failed try '
        'included', (time, rig) {
      // Bound by an earlier open.
      rig.opened();
      rig
        ..loadRows(time)
        ..server.script(_chat, ChatServerScript.rejectEdit);
      unawaited(rig.controller.open());
      rig.outbox.chat(_chat).edit(3, 'another text');
      time.elapse(const Duration(milliseconds: 100));
      rig.chats.asked.single.completeError(StateError('refused'));
      time.flushMicrotasks();
      expect(rig.controller.state.isFailed, isTrue);

      unawaited(rig.controller.open());
      rig.chats.asked.last.complete(rig.opened());
      time.flushMicrotasks();

      expect(missedOf(rig).notices, [
        isA<OutboxNotice$EditSettled>().having(
          (n) => n.settlement,
          'settlement',
          isA<EditSettlement$Rejected<Object?>>(),
        ),
      ]);
    });

    run('of a send, only where it ended', (time, rig) {
      rig.opened();
      time.flushMicrotasks();
      rig.server.script(_chat, ChatServerScript.reject);
      unawaited(rig.controller.open());
      rig.outbox.chat(_chat).sendText('refused one');
      time.elapse(const Duration(seconds: 1));
      rig.chats.asked.single.complete(rig.opened());
      time.flushMicrotasks();

      expect(missedOf(rig).notices, [
        isA<OutboxNotice$SendPhase>().having(
          (n) => n.phase,
          'phase',
          OutboxSendPhase.failed,
        ),
      ]);
    });

    run('a read elsewhere and a stale history, once the opening position is '
        'found', (time, rig) {
      final gate = Completer<void>();
      unawaited(rig.controller.open());
      rig.chats.asked.single.complete(
        rig.opened(window: _Window(gate: gate.future)),
      );
      time.flushMicrotasks();
      rig.readElsewhere.fire();
      rig.historyStale.fire();
      gate.complete();
      time.flushMicrotasks();

      expect(missedOf(rig).readElsewhere, isTrue);
      expect(missedOf(rig).historyStale, isTrue);
      expect(rig.readElsewhere.isHeard, isFalse);
    });

    run('whoever listens from the opened state on misses nothing and hears '
        'nothing twice', (time, rig) {
      rig.opened();
      final heard = <OutboxNotice>[];
      rig.controller.addListener(() {
        if (rig.controller.state.isOpened) {
          rig.outbox.chat(_chat).addNoticeListener(heard.add);
        }
      });
      unawaited(rig.controller.open());
      rig.chats.asked.single.complete(rig.opened());
      time.flushMicrotasks();
      expect(missedOf(rig).notices, isEmpty);

      rig
        ..loadRows(time)
        ..server.script(_chat, ChatServerScript.rejectEdit);
      rig.outbox.chat(_chat).edit(3, 'another text');
      time.elapse(const Duration(seconds: 1));
      expect(heard, [isA<OutboxNotice$EditSettled>()]);
      expect(missedOf(rig).notices, isEmpty);
    });
  });
}
