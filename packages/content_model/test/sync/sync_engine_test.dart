import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

const _a = CachedChatId('chat.a');
const _b = CachedChatId('chat.b');
const _c = CachedChatId('chat.c');

DateTime _at(int minute) => DateTime.utc(2026, 1, 1, 0, minute);

final _openedAt = DateTime.utc(2026, 1, 1, 12, 0, 0, 3, 7);

CachedMessage _row(int id) => CachedMessage(
  id: id,
  sender: 'peer',
  createdAt: _at(id),
  updatedAt: _at(id),
  body: 'body $id',
);

ChatSummary _summary(CachedChatId chat, {int top = 1, int unread = 0}) =>
    ChatSummary(
      chat: chat,
      title: 'title',
      unreadCount: unread,
      topMessage: ChatTopMessage(
        id: top,
        sender: 'peer',
        date: _at(top),
        preview: MessagePreview.text('p'),
        outgoing: false,
      ),
    );

SyncUpdate _read(int maxId, [CachedChatId chat = _a]) =>
    SyncUpdate.readInbox(chat, maxId: maxId, stillUnread: 0);

SyncUpdate _new(int id, [CachedChatId chat = _a]) =>
    SyncUpdate.newMessage(chat, _row(id), preview: MessagePreview.text('m$id'));

/// A chat's catch-up server that records what it was asked.
final class _ChatBoxes implements MessageChangesSource {
  final List<CachedChatId> asked = [];
  bool unreachable = false;

  @override
  Future<MessageChanges> changesSince(CachedChatId chat, String? cursor) async {
    asked.add(chat);
    if (unreachable) throw const MessageChangesUnreachable();
    return const MessageChanges.since([], cursor: 'c1');
  }
}

/// An engine over fakes, on fake time.
final class _H {
  _H(this.async, {SyncPolicy policy = SyncPolicy.mobile}) {
    source
      ..putChat(_summary(_a))
      ..putChat(_summary(_b, top: 2));
    engine = SyncEngine(
      source: source,
      store: store,
      policy: policy,
      connection: monitor,
      chatBoxes: MessageCatchUp(cache: store.messages, server: boxes),
    );
    engine
      ..addListener(() => phases.add(engine.value))
      ..followCommits(commits.add);
  }

  final FakeAsync async;
  final FakeSyncSource source = FakeSyncSource(date: _at(0));
  final FakeSyncStore store = FakeSyncStore();
  final ConnectionMonitor monitor = ConnectionMonitor();
  final _ChatBoxes boxes = _ChatBoxes();
  late final SyncEngine engine;
  final List<SyncPhase> phases = [];
  final List<SyncCommit> commits = [];

  SyncPhase get phase => engine.value;
  int get local => engine.state!.pts;

  void flush() => async.flushMicrotasks();

  void elapse(Duration duration) => async.elapse(duration);

  /// Launched with no state, synced and idle at the server's cursor.
  void synced() {
    engine.launched();
    flush();
    expect(phase, SyncPhase.idle);
  }

  /// A stored state at the start, with [missed] updates the feed lost.
  void stored({int missed = 0}) {
    unawaited(
      store.apply(
        SyncApplication(
          state: source.current,
          chats: [_summary(_a), _summary(_b, top: 2)],
        ),
      ),
    );
    flush();
    for (var i = 1; i <= missed; i++) {
      source.append([_read(i)], live: false);
    }
  }

  /// A batch past a gap held: one lost, one delivered.
  UpdateBatch holding() {
    final lost = source.append([_read(local + 1)], live: false);
    source.append([_read(local + 2)]);
    flush();
    expect(phase, SyncPhase.holding(gapAfter: lost.pts - 1));
    return lost;
  }

  /// A difference in flight, held at the source's gate.
  void catchingUp(SyncTrigger trigger) {
    source.gate.pause();
    engine.reconnected();
    flush();
    expect(phase, const SyncPhase.catchingUp(SyncTrigger.reconnect));
    expect(trigger, SyncTrigger.reconnect);
  }

  void paused() {
    engine.foregroundChanged(foreground: false);
    elapse(const Duration(seconds: 5));
    expect(phase, SyncPhase.paused);
  }

  void failed() {
    source.failure = Exception('refused');
    engine.reconnected();
    flush();
    expect(phase, isA<SyncPhase$Failed>());
    source.failure = null;
  }
}

/// One row of the state × trigger table.
typedef _Row = ({
  String phase,
  String trigger,
  String effect,
  void Function(_H h) arrange,
  void Function(_H h) act,
  void Function(_H h) check,
});

final List<_Row> _table = [
  (
    phase: 'idle',
    trigger: 'batch fits',
    effect: 'apply, commit, dispatch',
    arrange: (h) => h.synced(),
    act: (h) {
      h.source.append([_new(5)]);
      h.flush();
    },
    check: (h) {
      expect(h.phase, SyncPhase.idle);
      expect(h.local, h.source.pts);
      expect(h.store.applied.last.puts[_a], [_row(5)]);
      expect(h.commits.last.updates, [_new(5)]);
    },
  ),
  (
    phase: 'idle',
    trigger: 'duplicate',
    effect: 'drop',
    arrange: (h) {
      h.synced();
      h.source.append([_read(1)]);
      h.flush();
    },
    act: (h) {
      h.source.deliver(
        UpdateBatch([_read(1)], pts: h.local, ptsCount: 1, date: _at(0)),
      );
      h.flush();
    },
    check: (h) {
      expect(h.phase, SyncPhase.idle);
      expect(h.store.applied, hasLength(2));
    },
  ),
  (
    phase: 'idle',
    trigger: 'batch past a gap',
    effect: 'hold; holding; the gap wait starts',
    arrange: (h) => h.synced(),
    act: (h) {
      h.source.append([_read(1)], live: false);
      h.source.append([_read(2)]);
      h.flush();
    },
    check: (h) {
      expect(h.phase, const SyncPhase.holding(gapAfter: 0));
      expect(h.local, 0);
      expect(h.source.differenceRequests, isEmpty);
    },
  ),
  (
    phase: 'holding',
    trigger: 'the missing batch arrives',
    effect: 'apply every held one in order; idle; the wait stops',
    arrange: (h) {
      h.synced();
      h.holding();
    },
    act: (h) {
      h.source.deliver(
        UpdateBatch([_read(1)], pts: 1, ptsCount: 1, date: _at(0)),
      );
      h.flush();
      h.elapse(const Duration(seconds: 2));
    },
    check: (h) {
      expect(h.phase, SyncPhase.idle);
      expect(h.local, 2);
      expect(h.source.differenceRequests, isEmpty);
    },
  ),
  (
    phase: 'holding',
    trigger: 'the gap wait ends',
    effect: 'catchingUp(gap)',
    arrange: (h) {
      h.synced();
      h.holding();
      h.source.gate.pause();
    },
    act: (h) {
      h.elapse(const Duration(milliseconds: 999));
      expect(h.phase, isA<SyncPhase$Holding>());
      h.elapse(const Duration(milliseconds: 1));
    },
    check: (h) {
      expect(h.phase, const SyncPhase.catchingUp(SyncTrigger.gap));
      h.source.gate.resume();
      h.flush();
      expect(h.phase, SyncPhase.idle);
      expect(h.local, 2);
    },
  ),
  (
    phase: 'before launch',
    trigger: 'launched, state stored',
    effect: 'catchingUp(launch) with the launch cutoff',
    arrange: (h) => h.stored(missed: 3),
    act: (h) {
      h.source.gate.pause();
      h.engine.launched();
      h.flush();
    },
    check: (h) {
      expect(h.phase, const SyncPhase.catchingUp(SyncTrigger.launch));
      h.source.gate.resume();
      h.flush();
      expect(h.source.differenceLimits, [1000]);
      expect(h.source.stateRequests, 0);
      expect(h.local, 3);
      expect(h.phase, SyncPhase.idle);
    },
  ),
  (
    phase: 'before launch',
    trigger: 'launched, no state',
    effect: 'state and the first page; idle',
    arrange: (h) => h.source.append([_read(1)], live: false),
    act: (h) {
      h.engine.launched();
      h.flush();
    },
    check: (h) {
      expect(h.source.stateRequests, 1);
      expect(h.source.chatPageRequests, [null]);
      expect(h.source.differenceRequests, isEmpty);
      expect(h.local, 1);
      expect(h.store.applied.single.chats, hasLength(2));
      expect(h.phase, SyncPhase.idle);
    },
  ),
  (
    phase: 'paused',
    trigger: 'foreground',
    effect: 'catchingUp(foreground)',
    arrange: (h) {
      h.synced();
      h.paused();
      h.source.gate.pause();
    },
    act: (h) {
      h.engine.foregroundChanged(foreground: true);
      h.flush();
    },
    check: (h) {
      expect(h.phase, const SyncPhase.catchingUp(SyncTrigger.foreground));
      h.source.gate.resume();
      h.flush();
      expect(h.phase, SyncPhase.idle);
    },
  ),
  (
    phase: 'idle, not paused',
    trigger: 'foreground',
    effect: 'nothing; the pause wait stops',
    arrange: (h) {
      h.synced();
      h.engine.foregroundChanged(foreground: false);
      h.elapse(const Duration(seconds: 4));
    },
    act: (h) {
      h.engine.foregroundChanged(foreground: true);
      h.elapse(const Duration(seconds: 10));
    },
    check: (h) {
      expect(h.phase, SyncPhase.idle);
      expect(h.source.differenceRequests, isEmpty);
    },
  ),
  (
    phase: 'idle (mobile)',
    trigger: 'background',
    effect: 'paused after the pause wait',
    arrange: (h) => h.synced(),
    act: (h) {
      h.engine.foregroundChanged(foreground: false);
      h.elapse(const Duration(milliseconds: 4999));
      expect(h.phase, SyncPhase.idle);
      h.elapse(const Duration(milliseconds: 1));
    },
    check: (h) => expect(h.phase, SyncPhase.paused),
  ),
  (
    phase: 'holding (mobile)',
    trigger: 'background',
    effect: 'paused; the gap wait stops',
    arrange: (h) {
      h.synced();
      h.engine.foregroundChanged(foreground: false);
      h.elapse(const Duration(seconds: 4));
      h.holding();
    },
    act: (h) => h.elapse(const Duration(seconds: 3)),
    check: (h) {
      expect(h.phase, SyncPhase.paused);
      expect(h.source.differenceRequests, isEmpty);
    },
  ),
  (
    phase: 'idle, paused',
    trigger: 'reconnected',
    effect: 'catchingUp(reconnect), then paused again',
    arrange: (h) {
      h.synced();
      h.paused();
      h.source.gate.pause();
    },
    act: (h) {
      h.source.resubscribe();
      h.flush();
    },
    check: (h) {
      expect(h.phase, const SyncPhase.catchingUp(SyncTrigger.reconnect));
      h.source.gate.resume();
      h.flush();
      expect(h.phase, SyncPhase.paused);
    },
  ),
  (
    phase: 'idle',
    trigger: 'pushed past the cursor',
    effect: 'catchingUp(push)',
    arrange: (h) {
      h.synced();
      h.source.append([_read(1)], live: false);
      h.source.gate.pause();
    },
    act: (h) {
      h.engine.pushed(pts: 1);
      h.flush();
    },
    check: (h) {
      expect(h.phase, const SyncPhase.catchingUp(SyncTrigger.push));
      h.source.gate.resume();
      h.flush();
      expect(h.local, 1);
    },
  ),
  (
    phase: 'any',
    trigger: 'pushed at the cursor',
    effect: 'nothing',
    arrange: (h) => h.synced(),
    act: (h) {
      h.engine.pushed(pts: 0);
      h.flush();
    },
    check: (h) {
      expect(h.phase, SyncPhase.idle);
      expect(h.source.differenceRequests, isEmpty);
    },
  ),
  (
    phase: 'catchingUp',
    trigger: 'any trigger',
    effect: 'folded into one more difference after this one',
    arrange: (h) {
      h.synced();
      h.catchingUp(SyncTrigger.reconnect);
    },
    act: (h) {
      h.engine
        ..pushed()
        ..reconnected()
        ..pushed();
      h.flush();
      h.source.gate.resume();
      h.flush();
    },
    check: (h) {
      expect(h.source.differenceRequests, hasLength(2));
      expect(h.phase, SyncPhase.idle);
    },
  ),
  (
    phase: 'catchingUp',
    trigger: 'complete',
    effect: 'commit; the held batches placed; idle',
    arrange: (h) {
      h.synced();
      h.source.append([_read(1)], live: false);
      h.catchingUp(SyncTrigger.reconnect);
      // Arrives during the difference: placed against the new cursor.
      h.source.append([_read(2)]);
      h.flush();
    },
    act: (h) {
      h.source.gate.resume();
      h.flush();
    },
    check: (h) {
      expect(h.phase, SyncPhase.idle);
      expect(h.local, 2);
      expect([for (final a in h.store.applied) a.state.pts], [0, 2]);
    },
  ),
  (
    phase: 'catchingUp',
    trigger: 'slice',
    effect: 'commit; ask again from its state',
    arrange: (h) {
      h.synced();
      h.source.sliceLimit = 2;
      for (var i = 1; i <= 5; i++) {
        h.source.append([_read(i)], live: false);
      }
    },
    act: (h) {
      h.engine.reconnected();
      h.flush();
    },
    check: (h) {
      expect([for (final s in h.source.differenceRequests) s.pts], [0, 2, 4]);
      expect([for (final a in h.store.applied) a.state.pts], [0, 2, 4, 5]);
      expect(h.phase, SyncPhase.idle);
    },
  ),
  (
    phase: 'catchingUp',
    trigger: 'too long',
    effect: 'first page, chats catch up on their own, open chat told; idle',
    arrange: (h) {
      h.synced();
      h.source.append([_new(5)]);
      h.flush();
      h.source
        ..append([_read(5)], live: false)
        ..purge(h.source.pts);
    },
    act: (h) {
      h.engine.reconnected();
      h.flush();
    },
    check: (h) {
      expect(h.source.chatPageRequests, [null, null]);
      expect(h.local, h.source.pts);
      expect(h.boxes.asked, [_a]);
      // Rows kept: nothing dropped, nothing reset.
      expect(h.store.resetCount, 0);
      expect(h.store.applied.last.removedChats, isEmpty);
      expect(h.phase, SyncPhase.idle);
    },
  ),
  (
    phase: 'catchingUp',
    trigger: 'unreachable',
    effect: 'keep the cursor; idle',
    arrange: (h) {
      h.synced();
      h.source.append([_read(1)], live: false);
      h.source.unreachable = true;
    },
    act: (h) {
      h.engine.reconnected();
      h.flush();
      h.elapse(const Duration(minutes: 1));
    },
    check: (h) {
      expect(h.local, 0);
      expect(h.phase, SyncPhase.idle);
      expect(h.source.differenceRequests, hasLength(1));
    },
  ),
  (
    phase: 'catchingUp',
    trigger: 'refusal',
    effect: 'keep the cursor; failed',
    arrange: (h) {
      h.synced();
      h.source.append([_read(1)], live: false);
      h.source.failure = Exception('refused');
    },
    act: (h) {
      h.engine.reconnected();
      h.flush();
    },
    check: (h) {
      expect(h.local, 0);
      expect(h.phase, isA<SyncPhase$Failed>());
    },
  ),
  (
    phase: 'catchingUp',
    trigger: 'malformed answer (a slice that does not move)',
    effect: 'keep the cursor; failed',
    arrange: (h) {
      h.synced();
      h.source.append([_read(1)], live: false);
      h.source.sliceLimit = 0;
    },
    act: (h) {
      h.engine.reconnected();
      h.flush();
    },
    check: (h) {
      expect(h.local, 0);
      expect(h.phase, isA<SyncPhase$Failed>());
    },
  ),
  (
    phase: 'catchingUp',
    trigger: 'store failure',
    effect: 'keep the cursor; failed',
    arrange: (h) {
      h.synced();
      h.source.append([_read(1)], live: false);
      h.store.failure = Exception('disk');
    },
    act: (h) {
      h.engine.reconnected();
      h.flush();
    },
    check: (h) {
      expect(h.local, 0);
      expect(h.phase, isA<SyncPhase$Failed>());
    },
  ),
  (
    phase: 'idle',
    trigger: 'a store failure on a batch',
    effect: 'keep the cursor; failed',
    arrange: (h) {
      h.synced();
      h.store.failure = Exception('disk');
    },
    act: (h) {
      h.source.append([_read(1)]);
      h.flush();
    },
    check: (h) {
      expect(h.local, 0);
      expect(h.phase, isA<SyncPhase$Failed>());
    },
  ),
  (
    phase: 'failed',
    trigger: 'any trigger, any batch',
    effect: 'held: folded into the retry',
    arrange: (h) {
      h.synced();
      h.failed();
    },
    act: (h) {
      h.engine.reconnected();
      h.source.append([_read(1)]);
      h.flush();
    },
    check: (h) {
      expect(h.phase, isA<SyncPhase$Failed>());
      expect(h.local, 0);
      expect(h.source.differenceRequests, hasLength(1));
    },
  ),
  (
    phase: 'failed',
    trigger: 'the retry wait ends',
    effect: 'catchingUp(the failed trigger)',
    arrange: (h) {
      h.synced();
      h.source.append([_read(1)], live: false);
      h.failed();
      h.source.gate.pause();
    },
    act: (h) => h.elapse(const Duration(seconds: 1)),
    check: (h) {
      expect(h.phase, const SyncPhase.catchingUp(SyncTrigger.reconnect));
      h.source.gate.resume();
      h.flush();
      expect(h.phase, SyncPhase.idle);
      expect(h.local, 1);
    },
  ),
  (
    phase: 'any',
    trigger: 'followChat of a chat whose own catch-up is owed',
    effect: "that chat's catch-up",
    arrange: (h) {
      h.synced();
      h.source.append([_new(5)]);
      h.flush();
      h.boxes.unreachable = true;
      h.source
        ..append([_read(5)], live: false)
        ..purge(h.source.pts);
      h.engine.reconnected();
      h.flush();
      h.boxes.unreachable = false;
    },
    act: (h) {
      h.engine.followChat(_a, (_) {});
      h.flush();
    },
    check: (h) => expect(h.boxes.asked, [_a, _a]),
  ),
];

void main() {
  group('SyncEngine state × trigger', () {
    for (final row in _table) {
      test('${row.phase} | ${row.trigger} → ${row.effect}', () {
        fakeAsync((async) {
          final h = _H(async);
          row.arrange(h);
          row.act(h);
          row.check(h);
          h.engine.dispose();
        });
      });
    }
  });

  group('SyncEngine', () {
    test('desktop and web never pause in the background', () {
      for (final policy in [SyncPolicy.desktop, SyncPolicy.web]) {
        fakeAsync((async) {
          final h = _H(async, policy: policy)..synced();
          h.engine.foregroundChanged(foreground: false);
          h.elapse(const Duration(minutes: 10));
          expect(h.phase, SyncPhase.idle);
        });
      }
    });

    test('the launch cutoff on Wi-Fi, and only on the first difference', () {
      fakeAsync((async) {
        final h = _H(async)..stored(missed: 1);
        h.engine.launched(onWifi: true);
        h.flush();
        h.engine.reconnected();
        h.flush();
        expect(h.source.differenceLimits, [5000, null]);
      });
    });

    test('past the launch cutoff the answer is too long: list reloaded', () {
      fakeAsync((async) {
        final h = _H(async)..stored(missed: 1001);
        h.engine.launched();
        h.flush();
        expect(h.source.chatPageRequests, [null]);
        expect(h.local, 1001);
        expect(h.phase, SyncPhase.idle);
      });
    });

    test('an empty difference that moves only the date is stored, '
        'and no follower hears it', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final before = h.store.applied.length;
        h.source.date = _at(30);
        h.engine.reconnected();
        h.flush();
        expect(h.store.applied.length, before + 1);
        expect(h.store.applied.last.state, SyncState(pts: 0, date: _at(30)));
        expect(h.store.applied.last.chats, isEmpty);
        expect(h.engine.state, SyncState(pts: 0, date: _at(30)));
        expect(h.commits, hasLength(1), reason: 'only the start was heard');
        expect(h.phase, SyncPhase.idle);
      });
    });

    test('an empty difference at the stored state writes nothing', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final before = h.store.applied.length;
        h.engine.reconnected();
        h.flush();
        expect(h.store.applied.length, before);
        expect(h.source.differenceRequests, hasLength(1));
      });
    });

    test('Updating shows while a difference runs', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final statuses = <ConnectionStatus>[];
        h.monitor.addListener(() => statuses.add(h.monitor.value));
        h.catchingUp(SyncTrigger.reconnect);
        expect(h.monitor.value, ConnectionStatus.updating);
        h.source.gate.resume();
        h.flush();
        expect(statuses, [ConnectionStatus.updating, ConnectionStatus.online]);
      });
    });

    test('an unknown chat is fetched by id after the write, rows kept', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        h.source.putChat(_summary(_c, top: 7));
        h.source.append([_new(7, _c)]);
        h.flush();
        expect(h.source.chatsByIdRequests, [
          {_c},
        ]);
        expect(h.store.applied.last.chats, [_summary(_c, top: 7)]);
        expect(h.commits.last.chats, [_summary(_c, top: 7)]);
        expect(h.store.applied[h.store.applied.length - 2].puts[_c], [_row(7)]);
      });
    });

    test('an unknown chat the server does not reach stays out', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        h.source.gate.pause();
        h.source.append([_new(7, _c)]);
        h.flush();
        h.source.unreachable = true;
        h.source.gate.resume();
        h.flush();
        expect(h.phase, SyncPhase.idle);
        expect(h.local, 1);
      });
    });

    test('an open chat hears its committed changes', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final heard = <SyncChatChanges>[];
        final stop = h.engine.followChat(_a, heard.add);
        h.source.append([
          _new(5),
          _new(6),
          SyncUpdate.editMessage(
            _a,
            _row(5),
            preview: MessagePreview.text('e'),
          ),
          const SyncUpdate.deleteMessages(_a, [6]),
          const SyncUpdate.readInbox(_a, maxId: 5, stillUnread: 0),
          const SyncUpdate.readOutbox(_a, maxId: 4),
          _new(9, _b),
        ]);
        h.flush();
        stop();
        h.source.append([_new(10)]);
        h.flush();
        expect(heard, [
          SyncChatChanges(
            _a,
            upserted: const {5},
            deleted: const {6},
            newestId: 6,
            readInboxMaxId: 5,
            stillUnread: 0,
            readOutboxMaxId: 4,
          ),
        ]);
      });
    });

    test('the outbox hears the echoes of its sends', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final heard = <List<SyncEcho>>[];
        h.engine.followEchoes(heard.add);
        h.source.append([
          SyncUpdate.newMessage(
            _a,
            _row(5),
            preview: MessagePreview.text('m'),
            outgoing: true,
            clientMessageId: 'c5',
          ),
          _new(6),
        ]);
        h.flush();
        expect(heard, [
          [SyncEcho(_a, clientMessageId: 'c5', message: _row(5))],
        ]);
      });
    });

    test('a chat hint too long runs that chat on its own', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        h.source.append([const SyncUpdate.chatTooLong(_b)]);
        h.flush();
        expect(h.boxes.asked, [_b]);
        expect(h.source.chatsByIdRequests, [
          {_b},
        ]);
      });
    });

    test('after too long an open chat hears it is stale', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final heard = <SyncChatChanges>[];
        h.engine.followChat(_b, heard.add);
        h.source
          ..append([_read(1)], live: false)
          ..purge(h.source.pts);
        h.engine.reconnected();
        h.flush();
        expect(heard, [SyncChatChanges(_b, tooLong: true)]);
      });
    });

    test('the retry wait doubles, up to the cap', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        h.source.append([_read(1)], live: false);
        h.source.failure = Exception('refused');
        h.engine.reconnected();
        h.flush();
        final asked = <int>[];
        for (final seconds in [1, 2, 4, 8, 16, 32, 64, 64]) {
          h.elapse(
            Duration(seconds: seconds) - const Duration(milliseconds: 1),
          );
          asked.add(h.source.differenceRequests.length);
          h.elapse(const Duration(milliseconds: 1));
        }
        expect(asked, [1, 2, 3, 4, 5, 6, 7, 8]);
        expect(h.source.differenceRequests, hasLength(9));
        h.source.failure = null;
        h.elapse(const Duration(seconds: 64));
        expect(h.phase, SyncPhase.idle);
        expect(h.local, 1);
      });
    });

    test('launching twice throws', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        expect(h.engine.launched, throwsStateError);
      });
    });

    test('dispose stops the feed, the timers and the catch-up shown', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        h.holding();
        h.source.gate.pause();
        h.engine.reconnected();
        h.flush();
        expect(h.monitor.value, ConnectionStatus.updating);
        h.engine.dispose();
        expect(h.source.listenerCount, 0);
        expect(h.monitor.value, ConnectionStatus.online);
        h.source.gate.resume();
        h.elapse(const Duration(minutes: 5));
        expect(h.commits, hasLength(1));
      });
    });

    test('a follower that throws does not stop the engine', () {
      fakeAsync((async) {
        RecordingDiagnostics.install();
        final h = _H(async)..synced();
        h.engine.followCommits((_) => throw StateError('follower'));
        h.source.append([_read(1)]);
        h.flush();
        expect(h.phase, SyncPhase.idle);
        expect(h.local, 1);
      });
    });

    test('diagnostics carry cursors and counts, never user content', () {
      fakeAsync((async) {
        final diagnostics = RecordingDiagnostics.install();
        final h = _H(async)..synced();
        h.holding();
        h.elapse(const Duration(seconds: 1));
        h.source.append([_new(9)]);
        h.flush();
        final ops = {for (final e in diagnostics.events) e.op};
        expect(
          ops,
          containsAll([
            SyncOp.reset,
            SyncOp.gapHeld,
            SyncOp.difference,
            SyncOp.applied,
          ]),
        );
        for (final event in diagnostics.events) {
          expect(event.category, ChatEventCategory.navigation);
          for (final value in event.fields.values) {
            expect('$value', isNot(contains('m9')));
            expect('$value', isNot(contains('body')));
            expect('$value', isNot(contains('title')));
          }
        }
      });
    });
  });

  group('SyncEngine chat filters', () {
    ChatFilters filters(String title) => ChatFilters([
      ChatFilter(
        id: const ChatFilterId(1),
        title: title,
        kinds: ChatFilterKinds.groups,
        pinned: const [_b],
      ),
    ]);

    test('a start with no state takes the server\'s filters', () {
      fakeAsync((async) {
        final h = _H(async);
        h.source.userFilters = filters('Work');
        h.synced();
        expect(h.source.filtersRequests, 1);
        expect(h.store.applied.single.filters, filters('Work'));
        expect(h.commits.single.filters, filters('Work'));
      });
    });

    test('a filters update is stored with its state and heard', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        h.source.append([SyncUpdate.filters(filters('Home'))]);
        h.flush();
        expect(h.store.applied.last.filters, filters('Home'));
        expect(h.store.applied.last.state.pts, 1);
        expect(h.commits.last.filters, filters('Home'));
      });
    });

    test('the last filters update of a write wins', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        h.source.append([
          SyncUpdate.filters(filters('One')),
          _read(1),
          SyncUpdate.filters(filters('Two')),
        ]);
        h.flush();
        expect(h.store.applied.last.filters, filters('Two'));
      });
    });

    test('a write without a filters update leaves them', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        h.source.append([_read(1)]);
        h.flush();
        expect(h.store.applied.last.filters, isNull);
        expect(h.commits.last.filters, isNull);
      });
    });

    test('too long asks the filters again', () {
      fakeAsync((async) {
        final h = _H(async)..stored(missed: 1001);
        h.source.userFilters = filters('Late');
        h.engine.launched();
        h.flush();
        expect(h.source.filtersRequests, 1);
        expect(h.store.applied.last.filters, filters('Late'));
      });
    });

    test('a difference that lists the changes does not ask them', () {
      fakeAsync((async) {
        final h = _H(async)..stored(missed: 2);
        h.engine.launched();
        h.flush();
        expect(h.source.filtersRequests, 0);
      });
    });
  });

  group('SyncEngine message reactions', () {
    MessageReactions liked(int count) => MessageReactions([
      ReactionCount(const Reaction.emoji('👍'), count: count),
    ]);
    SyncUpdate react(int id, MessageReactions? reactions) =>
        SyncUpdate.messageReactions(_a, id, reactions);

    // The row [id] of the first chat as the cache holds it.
    CachedMessage? cached(_H h, int id) {
      CachedSpan? span;
      unawaited(h.store.messages.read(_a, id, id).then((s) => span = s));
      h.flush();
      return span!.messages.singleOrNull;
    }

    // Rows: the row held before, the updates of one batch, and the row
    // held after.
    final table =
        <(String, CachedMessage?, List<SyncUpdate> Function(), CachedMessage?)>[
          (
            'the picture is applied to the row held',
            _row(5),
            () => [react(5, liked(1))],
            _row(5).withReactions(liked(1)),
          ),
          (
            'a new picture replaces the one before',
            _row(5).withReactions(liked(1)),
            () => [react(5, liked(2))],
            _row(5).withReactions(liked(2)),
          ),
          (
            'null clears',
            _row(5).withReactions(liked(1)),
            () => [react(5, null)],
            _row(5),
          ),
          (
            'the last of a batch wins',
            _row(5),
            () => [react(5, liked(1)), react(5, liked(3))],
            _row(5).withReactions(liked(3)),
          ),
          (
            'a message not held is ignored',
            null,
            () => [react(5, liked(1))],
            null,
          ),
          (
            'a message new in the same batch takes it',
            null,
            () => [_new(5), react(5, liked(1))],
            _row(5).withReactions(liked(1)),
          ),
          (
            'an edit after it brings its own picture',
            _row(5),
            () => [
              react(5, liked(1)),
              SyncUpdate.editMessage(
                _a,
                _row(5).withReactions(liked(2)),
                preview: MessagePreview.text('edited'),
              ),
            ],
            _row(5).withReactions(liked(2)),
          ),
          (
            'a delete after it wins',
            _row(5),
            () => [
              react(5, liked(1)),
              const SyncUpdate.deleteMessages(_a, [5]),
            ],
            null,
          ),
          (
            'a message deleted before it stays deleted',
            _row(5),
            () => [
              const SyncUpdate.deleteMessages(_a, [5]),
              react(5, liked(1)),
            ],
            null,
          ),
          (
            'a chat removed after it goes whole',
            _row(5),
            () => [react(5, liked(1)), const SyncUpdate.chatRemoved(_a)],
            null,
          ),
          (
            'a chat removed before it stays gone',
            _row(5),
            () => [const SyncUpdate.chatRemoved(_a), react(5, liked(1))],
            null,
          ),
        ];

    for (final (name, before, updates, after) in table) {
      test(name, () {
        fakeAsync((async) {
          final h = _H(async)..synced();
          unawaited(h.store.messages.put(_a, [?before]));
          h.flush();

          h.source.append(updates());
          h.flush();

          expect(cached(h, 5), after);
          expect(h.local, h.source.current.pts);
        });
      });
    }

    test('it is written with its state, and the chat list does not move', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        List<ChatSummary>? stored() {
          List<ChatSummary>? chats;
          unawaited(h.store.readChats().then((read) => chats = read));
          h.flush();
          return chats;
        }

        final before = stored();

        final batch = h.source.append([react(1, liked(1))]);
        h.flush();

        expect(h.store.applied.last.state, batch.state);
        expect(h.store.applied.last.reactions, {
          _a: {1: liked(1)},
        });
        expect(h.store.applied.last.chats, isEmpty);
        expect(h.commits.last.chats, isEmpty);
        expect(before, hasLength(2));
        expect(stored(), before);
      });
    });

    test('an open chat hears which messages, apart from edits', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final heard = <SyncChatChanges>[];
        h.engine.followChat(_a, heard.add);

        h.source
          ..append([react(5, liked(1)), react(6, null)])
          ..append([_new(9), react(9, liked(1))])
          ..append([
            react(5, liked(1)),
            const SyncUpdate.deleteMessages(_a, [5]),
          ]);
        h.flush();

        expect(heard, [
          SyncChatChanges(_a, reacted: const {5, 6}),
          SyncChatChanges(_a, upserted: const {9}, newestId: 9),
          SyncChatChanges(_a, deleted: const {5}),
        ]);
      });
    });
  });

  group('SyncEngine content opened', () {
    const opened = SyncUpdate.contentOpened(_a, [5]);

    List<CachedMessage> cached(_H h) {
      CachedSpan? span;
      unawaited(h.store.messages.read(_a, 0, 100).then((s) => span = s));
      h.flush();
      return span!.messages;
    }

    // Rows: the row held before, the updates of one batch, and the row
    // held after.
    final table = <(String, CachedMessage?, List<SyncUpdate>, CachedMessage?)>[
      (
        'a row held is marked',
        _row(5),
        const [opened],
        _row(5).withContentOpened(),
      ),
      ('a message not held is skipped', null, const [opened], null),
      (
        'a message new in the same batch takes it',
        null,
        [_new(5), opened],
        _row(5).withContentOpened(),
      ),
      (
        'a row held keeps when',
        _row(5),
        [
          SyncUpdate.contentOpened(_a, const [5], at: _openedAt),
        ],
        _row(5).withContentOpened(at: _openedAt),
      ),
      (
        'a message new in the same batch keeps when',
        null,
        [
          _new(5),
          SyncUpdate.contentOpened(_a, const [5], at: _openedAt),
        ],
        _row(5).withContentOpened(at: _openedAt),
      ),
      (
        'opened twice in a batch: the first time counts',
        _row(5),
        [
          SyncUpdate.contentOpened(_a, const [5], at: _openedAt),
          SyncUpdate.contentOpened(_a, const [
            5,
          ], at: _openedAt.add(const Duration(minutes: 1))),
        ],
        _row(5).withContentOpened(at: _openedAt),
      ),
      (
        'reactions beside it do not clear it',
        _row(5),
        const [opened, SyncUpdate.messageReactions(_a, 5, null)],
        _row(5).withContentOpened(),
      ),
      (
        'an edit after it brings its own flag',
        _row(5),
        [
          opened,
          SyncUpdate.editMessage(
            _a,
            _row(5),
            preview: MessagePreview.text('edited'),
          ),
        ],
        _row(5),
      ),
      (
        'a delete after it wins',
        _row(5),
        const [
          opened,
          SyncUpdate.deleteMessages(_a, [5]),
        ],
        null,
      ),
      (
        'a message deleted before it stays deleted',
        _row(5),
        const [
          SyncUpdate.deleteMessages(_a, [5]),
          opened,
        ],
        null,
      ),
      (
        'a chat removed after it goes whole',
        _row(5),
        const [opened, SyncUpdate.chatRemoved(_a)],
        null,
      ),
      (
        'a chat removed before it stays gone',
        _row(5),
        const [SyncUpdate.chatRemoved(_a), opened],
        null,
      ),
      (
        'a kind this build does not know marks nothing',
        _row(5),
        const [SyncUpdate.unknown('content_opened')],
        _row(5),
      ),
    ];
    for (final (name, before, updates, after) in table) {
      test('$name, and the cursor moves', () {
        fakeAsync((async) {
          final h = _H(async)..synced();
          unawaited(h.store.messages.put(_a, [?before]));
          h.flush();

          h.source.append(updates);
          h.flush();

          expect(cached(h), [?after]);
          expect(h.phase, SyncPhase.idle);
          expect(h.local, h.source.current.pts);
        });
      });
    }

    test('it is written with its state, and the chat list does not move', () {
      fakeAsync((async) {
        final h = _H(async)..synced();

        final batch = h.source.append(const [opened]);
        h.flush();

        expect(h.store.applied.last.state, batch.state);
        expect(h.store.applied.last.opened, {
          _a: {5: null},
        });
        expect(h.store.applied.last.chats, isEmpty);
        expect(h.commits.last.chats, isEmpty);
        expect(h.commits.last.updates, const [opened]);
      });
    });

    test('an open chat hears which messages, apart from edits', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final heard = <SyncChatChanges>[];
        h.engine.followChat(_a, heard.add);

        h.source
          ..append(const [
            opened,
            SyncUpdate.messageReactions(_a, 5, null),
            SyncUpdate.contentOpened(_a, [6]),
          ])
          ..append([
            _new(9),
            const SyncUpdate.contentOpened(_a, [9]),
          ])
          ..append(const [
            opened,
            SyncUpdate.deleteMessages(_a, [5]),
          ]);
        h.flush();

        expect(heard, [
          SyncChatChanges(
            _a,
            reacted: const {5},
            opened: const {5: null, 6: null},
          ),
          SyncChatChanges(_a, upserted: const {9}, newestId: 9),
          SyncChatChanges(_a, deleted: const {5}),
        ]);
      });
    });

    test('opened here: marked and heard at once, the state left, also while '
        'a difference runs', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        unawaited(h.store.messages.put(_a, [_row(5), _row(6)]));
        h
          ..flush()
          ..catchingUp(SyncTrigger.reconnect);
        final before = h.local;
        final heard = <SyncChatChanges>[];
        h.engine.followChat(_a, heard.add);

        unawaited(h.engine.openedHere(_a, const {5}, at: _openedAt));
        h.flush();

        expect(cached(h), [_row(5).withContentOpened(at: _openedAt), _row(6)]);
        expect(cached(h).first.contentOpenedAt, _openedAt);
        expect(heard, [
          SyncChatChanges(_a, opened: {5: _openedAt}),
        ]);
        expect(h.local, before);
      });
    });

    test('opened here: the chat list says at once that what went is gone', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final once = _summary(_c, top: 7).copyWith(
          topMessage: () => ChatTopMessage(
            id: 7,
            sender: 'peer',
            date: DateTime.utc(2026),
            preview: const MessagePreview(
              kind: MessagePreviewKind.voice,
              viewOnce: true,
            ),
            outgoing: false,
          ),
        );
        unawaited(h.engine.addChats([once]));
        h.flush();
        final before = h.local;
        final told = h.commits.length;

        unawaited(h.engine.openedHere(_c, const {6}));
        h.flush();
        expect(h.commits, hasLength(told));

        unawaited(h.engine.openedHere(_c, const {7}));
        h.flush();
        expect(
          h.commits.last.chats.single.topMessage?.preview,
          once.topMessage!.preview.toSpent(),
        );
        expect(h.store.applied.last.chats, h.commits.last.chats);
        expect(h.local, before);
      });
    });

    test('opened here: a store that fails tells nobody', () {
      fakeAsync((async) {
        final h = _H(async)..synced();
        final heard = <SyncChatChanges>[];
        h.engine.followChat(_a, heard.add);
        final down = Exception('down');
        h.store.failure = down;

        expect(h.engine.openedHere(_a, const {5}), throwsA(down));
        h.flush();

        expect(heard, isEmpty);
      });
    });
  });
}
