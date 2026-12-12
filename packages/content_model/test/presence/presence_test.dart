import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

const _chat = CachedChatId('c');
const _other = CachedChatId('d');
const _self = UserId(1);
const _anna = UserId(2);
const _boris = UserId(3);
const _vera = UserId(4);

final DateTime _start = DateTime.utc(2026, 3, 5, 12);

SendAction _action(UserId user, SendActionKind kind, {CachedChatId? chat}) =>
    SendAction(chat: chat ?? _chat, user: user, name: 'u$user', kind: kind);

PresenceSignal _acts(
  UserId user, [
  SendActionKind kind = SendActionKind.typing,
]) => PresenceSignal.action(_action(user, kind));

/// A presence over a fake server on fake time, both clocks reading
/// [_start] plus the elapsed time (plus [skew] on the server's).
({Presence presence, FakePresenceSource server}) _make(
  FakeAsync async, {
  PresencePolicy policy = PresencePolicy.standard,
  Duration skew = Duration.zero,
  bool Function(CachedChatId chat)? canSend,
}) {
  final server = FakePresenceSource(
    clock: () => _start.add(async.elapsed).add(skew),
  );
  final presence = Presence(
    source: server,
    self: _self,
    policy: policy,
    now: () => _start.add(async.elapsed),
    canSendActions: canSend,
  );
  return (presence: presence, server: server);
}

List<UserId> _typers(Presence presence, [CachedChatId chat = _chat]) => [
  for (final action in presence.activityOf(chat).value.actions) action.user,
];

void main() {
  group('domain', () {
    test('an unknown wire kind reads as typing', () {
      expect(SendActionKind.fromValue('dancing'), SendActionKind.typing);
      expect(SendActionKind.fromValue(null), SendActionKind.typing);
      for (final kind in SendActionKind.values) {
        expect(SendActionKind.fromValue(kind.value), kind);
      }
    });

    test('only a sticker choice and recordings cancel', () {
      expect(
        {
          for (final kind in SendActionKind.values)
            if (kind.cancels) kind,
        },
        {
          SendActionKind.choosingSticker,
          SendActionKind.recordingVoice,
          SendActionKind.recordingRound,
        },
      );
    });

    test('a status is online only before its until', () {
      final status = UserStatus.online(_start);
      expect(
        status.isOnlineAt(_start.subtract(const Duration(seconds: 1))),
        isTrue,
      );
      expect(status.isOnlineAt(_start), isFalse);
      expect(UserStatus.offline(_start).isOnlineAt(_start), isFalse);
      expect(const UserStatus.recently().isHidden, isTrue);
      expect(UserStatus.offline(_start).isHidden, isFalse);
    });

    test('activities compare by their actions', () {
      expect(
        ChatActivity([_action(_anna, SendActionKind.typing)]),
        ChatActivity([_action(_anna, SendActionKind.typing)]),
      );
      expect(ChatActivity(const []), ChatActivity.none);
    });
  });

  group('policy', () {
    test('the presets per platform', () {
      final table = {
        PresencePolicy.android: (5000, 4000, 2000, 5900, 55, 1000, 2000, 300),
        PresencePolicy.ios: (1000, 5000, 1000, 8000, 30, 0, 0, 30),
        PresencePolicy.desktop: (5000, 5000, 5000, 6000, 120, 1000, 5000, 60),
        PresencePolicy.web: (6000, 5000, 6000, 6000, 50, 0, 0, 60),
      };
      for (final MapEntry(key: policy, value: row) in table.entries) {
        expect((
          policy.typingInterval.inMilliseconds,
          policy.uploadInterval.inMilliseconds,
          policy.stickerInterval.inMilliseconds,
          policy.actionLife.inMilliseconds,
          policy.heartbeat.inSeconds,
          policy.onlineAfterShown.inMilliseconds,
          policy.offlineDelay.inMilliseconds,
          policy.groupOnlinePoll.inSeconds,
        ), row);
      }
      expect(PresencePolicy.standard, PresencePolicy.android);
      expect(PresencePolicy.desktop.idleOffline, const Duration(seconds: 30));
      expect(PresencePolicy.web.inferredOnline, const Duration(seconds: 60));
      expect(
        PresencePolicy.android.inferredOnline,
        const Duration(seconds: 30),
      );
    });

    test('a kind takes its window and life', () {
      const policy = PresencePolicy.android;
      expect(policy.intervalOf(SendActionKind.typing), policy.typingInterval);
      expect(
        policy.intervalOf(SendActionKind.uploadingVideo),
        policy.uploadInterval,
      );
      expect(
        policy.intervalOf(SendActionKind.choosingSticker),
        policy.stickerInterval,
      );
      expect(policy.lifeOf(SendActionKind.playingGame), policy.gameLife);
      expect(policy.lifeOf(SendActionKind.uploadingPhoto), policy.actionLife);
    });
  });

  group('received actions: state × trigger', () {
    test('none, an action: it shows and lives its life', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.emit(_acts(_anna));
        expect(_typers(presence), [_anna]);

        async.elapse(const Duration(milliseconds: 5899));
        expect(_typers(presence), [_anna]);
        async.elapse(const Duration(milliseconds: 1));
        expect(_typers(presence), isEmpty);
      });
    });

    test('the same action again: its life restarts, nobody hears', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        var heard = 0;
        presence.activityOf(_chat).addListener(() => heard++);
        server.emit(_acts(_anna));
        async.elapse(const Duration(seconds: 4));
        server.emit(_acts(_anna));
        async.elapse(const Duration(seconds: 4));

        expect(_typers(presence), [_anna]);
        expect(heard, 1);
        async.elapse(const Duration(seconds: 2));
        expect(_typers(presence), isEmpty);
      });
    });

    test('another kind from the same user replaces it in place', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server
          ..emit(_acts(_anna))
          ..emit(_acts(_boris))
          ..emit(_acts(_anna, SendActionKind.uploadingPhoto));

        expect(presence.activityOf(_chat).value.actions, [
          _action(_anna, SendActionKind.uploadingPhoto),
          _action(_boris, SendActionKind.typing),
        ]);
      });
    });

    test('several users keep first-heard order', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server
          ..emit(_acts(_boris))
          ..emit(_acts(_anna))
          ..emit(_acts(_vera));
        expect(_typers(presence), [_boris, _anna, _vera]);
      });
    });

    test('a cancel and a message from the user remove them', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server
          ..emit(_acts(_anna))
          ..emit(_acts(_boris))
          ..emit(const PresenceSignal.cancel(_chat, _anna));
        expect(_typers(presence), [_boris]);

        presence.heardMessage(_chat, _boris);
        expect(_typers(presence), isEmpty);
      });
    });

    test("a message in another chat leaves this chat's action", () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.emit(_acts(_anna));
        presence.heardMessage(_other, _anna);
        expect(_typers(presence), [_anna]);
      });
    });

    test('a game lives longer', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.emit(_acts(_anna, SendActionKind.playingGame));
        async.elapse(const Duration(seconds: 29));
        expect(_typers(presence), [_anna]);
        async.elapse(const Duration(seconds: 1));
        expect(_typers(presence), isEmpty);
      });
    });

    test('each user expires on their own', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.emit(_acts(_anna));
        async.elapse(const Duration(seconds: 3));
        server.emit(_acts(_boris));
        async.elapse(const Duration(seconds: 3));
        expect(_typers(presence), [_boris]);
        async.elapse(const Duration(seconds: 3));
        expect(_typers(presence), isEmpty);
      });
    });

    test('hiding the app clears every chat', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence.shown();
        server
          ..emit(_acts(_anna))
          ..emit(
            PresenceSignal.action(
              _action(_boris, SendActionKind.typing, chat: _other),
            ),
          );
        presence.hidden();
        expect(_typers(presence), isEmpty);
        expect(_typers(presence, _other), isEmpty);
      });
    });

    test('the link back after a drop clears; the first link up does not', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server
          ..emit(_acts(_anna))
          ..restoreLink();
        expect(_typers(presence), [_anna]);

        server
          ..dropLink()
          ..restoreLink();
        expect(_typers(presence), isEmpty);
      });
    });

    test("the signed-in user's own action is ignored", () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.emit(_acts(_self));
        expect(_typers(presence), isEmpty);
      });
    });
  });

  group('statuses: state × trigger', () {
    test('watching asks once for every user of the same turn', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.statusOf[_anna] = UserStatus.offline(_start);
        presence
          ..watchUsers({_anna})
          ..watchUsers({_anna, _boris});
        expect(presence.statusOf(_anna).value, isNull);
        async.flushMicrotasks();

        expect(server.statusRequests, [
          {_anna, _boris},
        ]);
        expect(presence.statusOf(_anna).value, UserStatus.offline(_start));
        expect(presence.statusOf(_boris).value, isNull);
      });
    });

    test('a watched user is not asked again until a trigger', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        final release = presence.watchUsers({_anna});
        async.flushMicrotasks();
        presence.watchUsers({_anna});
        async.flushMicrotasks();
        expect(server.statusRequests, hasLength(1));

        release();
        release();
        presence.watchUsers({_anna});
        async.flushMicrotasks();
        expect(server.statusRequests, hasLength(1), reason: 'still watched');
      });
    });

    test('a pushed status shows', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.emit(PresenceSignal.status(_anna, UserStatus.offline(_start)));
        expect(presence.statusOf(_anna).value, UserStatus.offline(_start));
      });
    });

    test('online turns into last seen at its until', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        final until = _start.add(const Duration(seconds: 70));
        server.emit(PresenceSignal.status(_anna, UserStatus.online(until)));
        final status = presence.statusOf(_anna);
        async.elapse(const Duration(seconds: 69));
        expect(status.value, UserStatus.online(until));

        async.elapse(const Duration(seconds: 1));
        expect(status.value, UserStatus.offline(until));
      });
    });

    test('the until is read on the server clock', () {
      fakeAsync((async) {
        // The server runs 10 s ahead: its until comes 10 s sooner here.
        final (:presence, :server) = _make(
          async,
          skew: const Duration(seconds: 10),
        );
        presence.shown();
        async.elapse(const Duration(seconds: 1));
        expect(presence.serverOffset, const Duration(seconds: 10));

        final until = presence.serverNow.add(const Duration(seconds: 70));
        server.emit(PresenceSignal.status(_anna, UserStatus.online(until)));
        async.elapse(const Duration(seconds: 70));
        expect(presence.statusOf(_anna).value, UserStatus.offline(until));
      });
    });

    test('a hidden user reads online for a while after acting', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server
          ..emit(const PresenceSignal.status(_anna, UserStatus.recently()))
          ..emit(_acts(_anna));
        final status = presence.statusOf(_anna);
        expect(status.value, isA<UserStatus$Online>());

        async.elapse(const Duration(seconds: 30));
        expect(status.value, const UserStatus.recently());

        presence.heardMessage(_chat, _anna);
        expect(status.value, isA<UserStatus$Online>());
      });
    });

    test('a user with an exact status is never inferred online', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server
          ..emit(PresenceSignal.status(_anna, UserStatus.offline(_start)))
          ..emit(_acts(_anna));
        expect(presence.statusOf(_anna).value, UserStatus.offline(_start));
      });
    });

    test('shown after hidden and the link back ask every watched user', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence
          ..watchUsers({_anna, _boris})
          ..shown();
        async.flushMicrotasks();
        expect(server.statusRequests, hasLength(1));

        presence
          ..hidden()
          ..shown();
        async.flushMicrotasks();
        server
          ..dropLink()
          ..restoreLink();
        async.flushMicrotasks();

        expect(server.statusRequests, [
          {_anna, _boris},
          {_anna, _boris},
          {_anna, _boris},
        ]);
      });
    });

    test('an unreachable server leaves the status as it was', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.unreachable = true;
        presence.watchUsers({_anna});
        async.flushMicrotasks();
        expect(presence.statusOf(_anna).value, isNull);
      });
    });
  });

  group('own status: state × trigger', () {
    test('Android: online 1 s after shown, then every 55 s', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence.shown();
        async.elapse(const Duration(milliseconds: 999));
        expect(server.onlineCalls, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(server.onlineCalls, [true]);

        async.elapse(const Duration(seconds: 55));
        expect(server.onlineCalls, [true, true]);
      });
    });

    test('Android: offline 2 s after hidden', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence.shown();
        async.elapse(const Duration(seconds: 1));
        presence.hidden();
        async.elapse(const Duration(milliseconds: 1999));
        expect(server.onlineCalls, [true]);
        async.elapse(const Duration(milliseconds: 1));
        expect(server.onlineCalls, [true, false]);
        expect(presence.own.isOnline, isFalse);

        async.elapse(const Duration(minutes: 5));
        expect(server.onlineCalls, [
          true,
          false,
        ], reason: 'no heartbeat hidden');
      });
    });

    test('shown again within the delay: no offline, the heartbeat goes on', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence.shown();
        async.elapse(const Duration(seconds: 1));
        presence.hidden();
        async.elapse(const Duration(seconds: 1));
        presence.shown();
        // Online confirmed at 1 s: the next heartbeat is at 56 s.
        async.elapse(const Duration(seconds: 53));
        expect(server.onlineCalls, [true]);
        async.elapse(const Duration(seconds: 1));
        expect(server.onlineCalls, [true, true]);
      });
    });

    test('a failed online is sent again after 5 s', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.unreachable = true;
        presence.shown();
        async.elapse(const Duration(seconds: 1));
        server.unreachable = false;
        async.elapse(const Duration(seconds: 5));
        expect(server.onlineCalls, [true, true]);
        expect(presence.own.isOnline, isTrue);
      });
    });

    test('the link back after a drop sends online at once while shown', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence.shown();
        async.elapse(const Duration(seconds: 10));
        server
          ..dropLink()
          ..restoreLink();
        async.flushMicrotasks();
        expect(server.onlineCalls, [true, true]);
      });
    });

    test('iOS: online and offline at once, every 30 s', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async, policy: PresencePolicy.ios);
        presence.shown();
        async.flushMicrotasks();
        expect(server.onlineCalls, [true]);
        async.elapse(const Duration(seconds: 30));
        expect(server.onlineCalls, [true, true]);
        presence.hidden();
        async.flushMicrotasks();
        expect(server.onlineCalls, [true, true, false]);
      });
    });

    test('desktop: offline after 30 s idle, online at the next input', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(
          async,
          policy: PresencePolicy.desktop,
        );
        presence.shown();
        async.elapse(const Duration(seconds: 20));
        presence.userActive();
        async.elapse(const Duration(seconds: 29));
        expect(server.onlineCalls, [true]);
        async.elapse(const Duration(seconds: 1));
        expect(server.onlineCalls, [true, false]);

        presence.userActive();
        async.flushMicrotasks();
        expect(server.onlineCalls, [true, false, true]);
      });
    });

    test('desktop: offline 5 s after the window hides', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(
          async,
          policy: PresencePolicy.desktop,
        );
        presence.shown();
        async.elapse(const Duration(seconds: 1));
        presence.hidden();
        async.elapse(const Duration(seconds: 5));
        expect(server.onlineCalls, [true, false]);
      });
    });

    test('web: every 50 s, offline on blur', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async, policy: PresencePolicy.web);
        presence.shown();
        async.elapse(const Duration(seconds: 50));
        presence.hidden();
        async.flushMicrotasks();
        expect(server.onlineCalls, [true, true, false]);
      });
    });
  });

  group('own actions: state × trigger', () {
    test('a burst of 20 keys in 1 s sends one typing', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        for (var key = 0; key < 20; key++) {
          presence.userActed(_chat, SendActionKind.typing);
          async.elapse(const Duration(milliseconds: 50));
        }
        expect(server.sentActions, [
          (chat: _chat, kind: SendActionKind.typing),
        ]);
      });
    });

    test('the window passed sends again; per chat and kind', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence
          ..userActed(_chat, SendActionKind.typing)
          ..userActed(_other, SendActionKind.typing)
          ..userActed(_chat, SendActionKind.uploadingPhoto);
        async.elapse(const Duration(seconds: 4));
        presence
          ..userActed(_chat, SendActionKind.typing)
          ..userActed(_chat, SendActionKind.uploadingPhoto);
        async.elapse(const Duration(seconds: 1));
        presence.userActed(_chat, SendActionKind.typing);

        expect(server.sentActions, [
          (chat: _chat, kind: SendActionKind.typing),
          (chat: _other, kind: SendActionKind.typing),
          (chat: _chat, kind: SendActionKind.uploadingPhoto),
          (chat: _chat, kind: SendActionKind.uploadingPhoto),
          (chat: _chat, kind: SendActionKind.typing),
        ]);
      });
    });

    test('typing stopped sends no cancel; a sticker choice does', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence
          ..userActed(_chat, SendActionKind.typing)
          ..userStopped(_chat)
          ..userActed(_other, SendActionKind.choosingSticker)
          ..userStopped(_other);
        expect(server.sentActions, [
          (chat: _chat, kind: SendActionKind.typing),
          (chat: _other, kind: SendActionKind.choosingSticker),
          (chat: _other, kind: null),
        ]);
      });
    });

    test('a sticker choice past its life is not cancelled', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence.userActed(_chat, SendActionKind.choosingSticker);
        async.elapse(const Duration(seconds: 6));
        presence.userStopped(_chat);
        expect(server.sentActions, hasLength(1));
      });
    });

    test('a message sent opens every window of the chat', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence
          ..userActed(_chat, SendActionKind.typing)
          ..messageSent(_chat)
          ..userActed(_chat, SendActionKind.typing);
        expect(server.sentActions, hasLength(2));
      });
    });

    test('hiding the app cancels the sticker choice', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence
          ..shown()
          ..userActed(_chat, SendActionKind.choosingSticker)
          ..hidden();
        expect(server.sentActions.last, (chat: _chat, kind: null));
      });
    });

    test("the host's guard stops every send", () {
      fakeAsync((async) {
        final (:presence, :server) = _make(
          async,
          canSend: (chat) => chat != _chat,
        );
        presence
          ..userActed(_chat, SendActionKind.typing)
          ..userActed(_other, SendActionKind.typing);
        expect(server.sentActions, [
          (chat: _other, kind: SendActionKind.typing),
        ]);
      });
    });

    test(
      'a peer offline for over 30 s, or hidden past recently, hears none',
      () {
        fakeAsync((async) {
          final (:presence, :server) = _make(async);
          server
            ..emit(
              PresenceSignal.status(
                _anna,
                UserStatus.offline(
                  _start.subtract(const Duration(seconds: 31)),
                ),
              ),
            )
            ..emit(
              PresenceSignal.status(
                _boris,
                UserStatus.offline(
                  _start.subtract(const Duration(seconds: 20)),
                ),
              ),
            )
            ..emit(const PresenceSignal.status(_vera, UserStatus.withinWeek()))
            ..emit(
              const PresenceSignal.status(UserId(5), UserStatus.recently()),
            );
          presence
            ..userActed(_chat, SendActionKind.typing, peer: _anna)
            ..userActed(
              const CachedChatId('b'),
              SendActionKind.typing,
              peer: _boris,
            )
            ..userActed(
              const CachedChatId('v'),
              SendActionKind.typing,
              peer: _vera,
            )
            ..userActed(
              const CachedChatId('r'),
              SendActionKind.typing,
              peer: const UserId(5),
            )
            ..userActed(
              const CachedChatId('u'),
              SendActionKind.typing,
              peer: const UserId(6),
            );
          expect(
            [for (final sent in server.sentActions) sent.chat],
            [
              const CachedChatId('b'),
              const CachedChatId('r'),
              const CachedChatId('u'),
            ],
          );
        });
      },
    );
  });

  group('group online: state × trigger', () {
    test('watched: asked now and every poll while shown', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        server.onlineOf[_chat] = const ChatOnline(members: 10, online: 3);
        presence.shown();
        final release = presence.watchChat(_chat);
        async.flushMicrotasks();
        expect(
          presence.onlineOf(_chat).value,
          const ChatOnline(members: 10, online: 3),
        );

        async.elapse(const Duration(seconds: 300));
        expect(server.onlineRequests, hasLength(2));

        release();
        async.elapse(const Duration(seconds: 600));
        expect(server.onlineRequests, hasLength(2));
      });
    });

    test('hidden stops the poll; shown asks at once', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async, policy: PresencePolicy.ios);
        presence
          ..shown()
          ..watchChat(_chat)
          ..hidden();
        async.elapse(const Duration(minutes: 5));
        expect(server.onlineRequests, hasLength(1));

        presence.shown();
        async.elapse(const Duration(seconds: 30));
        expect(server.onlineRequests, hasLength(3));
      });
    });

    test('watched while hidden waits for shown', () {
      fakeAsync((async) {
        final (:presence, :server) = _make(async);
        presence.watchChat(_chat);
        async.flushMicrotasks();
        expect(server.onlineRequests, isEmpty);
        presence.shown();
        async.flushMicrotasks();
        expect(server.onlineRequests, [_chat]);
      });
    });
  });

  test('dispose stops the feed and every timer', () {
    fakeAsync((async) {
      final (:presence, :server) = _make(async);
      presence
        ..shown()
        ..watchChat(_chat)
        ..dispose();
      server.emit(_acts(_anna));
      async.elapse(const Duration(minutes: 10));
      expect(server.listenerCount, 0);
      expect(server.onlineCalls, isEmpty);
    });
  });

  PresenceSourceContract.run(() {
    final server = FakePresenceSource()
      ..statusOf[_anna] = const UserStatus.recently()
      ..statusOf[_boris] = UserStatus.offline(_start)
      ..onlineOf[_chat] = const ChatOnline(members: 3, online: 1);
    return PresenceSourceHarness(
      source: server,
      visible: {_anna, _boris},
      stranger: _vera,
      group: _chat,
    );
  });
}
