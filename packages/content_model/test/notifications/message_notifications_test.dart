import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:listen/listen.dart';
import 'package:test/test.dart';

const _a = CachedChatId('a');
const _b = CachedChatId('b');
const _c = CachedChatId('c');

final DateTime _start = DateTime.utc(2026, 3, 5, 12);

CachedMessage _row(int id, {String sender = 'Anna'}) => CachedMessage(
  id: id,
  sender: sender,
  createdAt: _start.add(Duration(seconds: id)),
  updatedAt: _start.add(Duration(seconds: id)),
  body: '',
);

SyncUpdate _new(
  int id, [
  CachedChatId chat = _a,
  bool outgoing = false,
  bool mention = false,
]) => SyncUpdate.newMessage(
  chat,
  _row(id),
  preview: MessagePreview.text('m$id'),
  outgoing: outgoing,
  mentionsMe: mention,
);

ChatSummary _summary(
  CachedChatId chat, {
  ChatKind kind = ChatKind.direct,
  bool muted = false,
  int unread = 1,
  int read = 0,
}) => ChatSummary(
  chat: chat,
  title: 'Chat $chat',
  kind: kind,
  muted: muted,
  unreadCount: unread,
  readInboxMaxId: read,
);

SyncCommit _commit(
  List<SyncUpdate> updates, {
  List<ChatSummary> chats = const [],
  Set<CachedChatId> removed = const {},
}) => SyncCommit(
  state: SyncState(pts: 1, date: _start),
  updates: updates,
  chats: chats,
  removedChats: removed,
);

final class _Harness {
  _Harness(
    this.async, {
    NotificationPolicy policy = NotificationPolicy.standard,
    NotificationSettings? settings,
    bool foreground = false,
  }) : settings = ValueNotifier(settings ?? policy.defaults) {
    notifications = MessageNotifications(
      sink: sink,
      policy: policy,
      settings: this.settings,
      visibleChat: visible,
      chats: () => chats.values,
      onResponse: responses.add,
      now: () => _start.add(async.elapsed),
    )..foregroundChanged(foreground: foreground);
  }

  final FakeAsync async;
  final FakeNotificationSink sink = FakeNotificationSink();
  final ValueNotifier<NotificationSettings> settings;
  final ValueNotifier<CachedChatId?> visible = ValueNotifier(null);
  final Map<CachedChatId, ChatSummary> chats = {};
  final List<NoticeResponse> responses = [];
  late final MessageNotifications notifications;

  /// Commits [updates] with [summaries] stored (and known to the list).
  void hear(
    List<SyncUpdate> updates, {
    List<ChatSummary> summaries = const [],
    Set<CachedChatId> removed = const {},
    bool catchUp = false,
  }) {
    for (final summary in summaries) {
      chats[summary.chat] = summary;
    }
    removed.forEach(chats.remove);
    notifications.heard(
      _commit(updates, chats: summaries, removed: removed),
      catchUp: catchUp,
    );
    async.flushMicrotasks();
  }

  /// A new incoming message [id] in [chat], its summary stored.
  void arrive(
    int id, {
    CachedChatId chat = _a,
    ChatKind kind = ChatKind.direct,
    bool muted = false,
    bool mention = false,
    bool catchUp = false,
  }) => hear(
    [_new(id, chat, false, mention)],
    summaries: [_summary(chat, kind: kind, muted: muted, unread: id)],
    catchUp: catchUp,
  );

  List<int> shownIds(CachedChatId chat) => [
    for (final notice in sink.shown[chat]?.notices ?? const <MessageNotice>[])
      notice.messageId,
  ];

  NoticeAlert get lastAlert => sink.posts.last.alert;
}

void main() {
  group('the board (state x trigger)', () {
    test('an incoming message while hidden posts with the system alert', () {
      fakeAsync((async) {
        final h = _Harness(async)..arrive(1);

        expect(h.shownIds(_a), [1]);
        expect(h.lastAlert, const NoticeAlert.system());
        expect(h.sink.shown[_a]!.title, 'Chat a');
        expect(h.sink.badge, 1);
      });
    });

    test('a second message joins the chat\'s notification', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..arrive(1)
          ..arrive(2);

        expect(h.shownIds(_a), [1, 2]);
        expect(h.sink.posts, hasLength(2));
      });
    });

    test('an outgoing message changes nothing', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..hear([_new(1, _a, true)], summaries: [_summary(_a, unread: 0)]);

        expect(h.sink.posts, isEmpty);
      });
    });

    test('a muted chat stays quiet, a mention in it notifies', () {
      fakeAsync((async) {
        final h = _Harness(async)..arrive(1, muted: true);
        expect(h.sink.posts, isEmpty);

        h.arrive(2, muted: true, mention: true);
        expect(h.shownIds(_a), [2]);
        expect(h.lastAlert, const NoticeAlert.system());
      });
    });

    test('a kind turned off stays quiet', () {
      fakeAsync((async) {
        final h = _Harness(
          async,
          settings: NotificationSettings(
            account: AccountNotifySettings(
              group: KindNotifySettings(mute: ChatMute.forever),
            ),
          ),
        )..arrive(1, kind: ChatKind.group);

        expect(h.sink.posts, isEmpty);
      });
    });

    test('a kind with preview off shows no words', () {
      fakeAsync((async) {
        final h = _Harness(
          async,
          settings: const NotificationSettings(
            account: AccountNotifySettings(
              direct: KindNotifySettings(preview: false),
            ),
          ),
        )..arrive(1);

        expect(h.sink.shown[_a]!.newest.preview, isNull);
      });
    });

    test(
      'the open, visible chat shows nothing and plays the in-chat sound',
      () {
        fakeAsync((async) {
          final h = _Harness(async, foreground: true);
          h.visible.value = _a;
          h.arrive(1);

          expect(h.sink.posts, isEmpty);
          expect(h.sink.alerts.single.alert, const NoticeAlert.inChat());
        });
      },
    );

    test('the in-chat sound follows its setting and the policy', () {
      fakeAsync((async) {
        final off = _Harness(
          async,
          foreground: true,
          settings: const NotificationSettings(inChatSound: false),
        );
        off.visible.value = _a;
        off.arrive(1);
        expect(off.sink.alerts, isEmpty);

        final desktop = _Harness(
          async,
          foreground: true,
          policy: NotificationPolicy.desktop,
        );
        desktop.visible.value = _a;
        desktop.arrive(1);
        expect(desktop.sink.alerts, isEmpty);
      });
    });

    test('a visible chat while the app is hidden notifies', () {
      fakeAsync((async) {
        final h = _Harness(async);
        h.visible.value = _a;
        h.arrive(1);

        expect(h.shownIds(_a), [1]);
      });
    });

    test('a catch-up posts quietly', () {
      fakeAsync((async) {
        final h = _Harness(async)..arrive(1, catchUp: true);

        expect(h.shownIds(_a), [1]);
        expect(h.lastAlert, const NoticeAlert.none());
      });
    });

    test('an edit is ignored', () {
      fakeAsync((async) {
        final h = _Harness(async)..arrive(1);
        h.sink.clearLog();
        h.hear([
          SyncUpdate.editMessage(
            _a,
            _row(1),
            preview: MessagePreview.text('edited'),
          ),
        ]);

        expect(h.sink.posts, isEmpty);
        expect(h.sink.shown[_a]!.newest.preview, MessagePreview.text('m1'));
      });
    });

    test('a read removes the notices at or below it', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..arrive(1)
          ..arrive(2)
          ..hear([const SyncUpdate.readInbox(_a, maxId: 1, stillUnread: 1)]);
        expect(h.shownIds(_a), [2]);
        expect(h.lastAlert, const NoticeAlert.none());

        h.hear([const SyncUpdate.readInbox(_a, maxId: 2, stillUnread: 0)]);
        expect(h.sink.shown, isEmpty);
        expect(h.sink.removals, [_a]);
      });
    });

    test('a message at or below the read mark is not shown', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..hear([_new(3)], summaries: [_summary(_a, read: 5)]);

        expect(h.sink.posts, isEmpty);
      });
    });

    test('a chat summary with no unread left clears the chat', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..arrive(1)
          ..hear([], summaries: [_summary(_a, unread: 0)]);

        expect(h.sink.shown, isEmpty);
      });
    });

    test('a delete removes those messages, the chat with the last', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..arrive(1)
          ..arrive(2)
          ..hear([
            const SyncUpdate.deleteMessages(_a, [2]),
          ]);
        expect(h.shownIds(_a), [1]);

        h.hear([
          const SyncUpdate.deleteMessages(_a, [1]),
        ]);
        expect(h.sink.shown, isEmpty);
      });
    });

    test('muting the chat removes it, keeping mentions', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..arrive(1)
          ..arrive(2, mention: true)
          ..hear([], summaries: [_summary(_a, muted: true, unread: 2)]);
        expect(h.shownIds(_a), [2]);

        final plain = _Harness(async)
          ..arrive(1)
          ..hear([], summaries: [_summary(_a, muted: true)]);
        expect(plain.sink.shown, isEmpty);
      });
    });

    test('a chat removed is removed', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..arrive(1)
          ..hear([const SyncUpdate.chatRemoved(_a)], removed: {_a});

        expect(h.sink.shown, isEmpty);
      });
    });

    test('a read here takes its notices at once, before the sync', () {
      fakeAsync((async) {
        final h = _Harness(async, foreground: true)
          ..arrive(1)
          ..arrive(2);
        expect(h.sink.shown, isNotEmpty);
        h.notifications.readHere(_a, 2);
        expect(h.sink.shown, isEmpty);
      });
    });

    test('opening a chat keeps its notices: only reads take them', () {
      fakeAsync((async) {
        final h = _Harness(async, foreground: true)
          ..arrive(1)
          ..arrive(2);
        h.visible.value = _a;
        async.flushMicrotasks();
        // Open above the new messages: nothing read, the notices stay.
        expect(h.sink.shown, isNotEmpty);

        h.hear([const SyncUpdate.readInbox(_a, maxId: 1, stillUnread: 1)]);
        async.elapse(const Duration(seconds: 3));
        expect(h.sink.shown, isNotEmpty, reason: 'message 2 is still unread');

        h.hear([const SyncUpdate.readInbox(_a, maxId: 2, stillUnread: 0)]);
        async.elapse(const Duration(seconds: 3));
        expect(h.sink.shown, isEmpty);
      });
    });

    test('a message in the open, visible chat is not shown', () {
      fakeAsync((async) {
        final h = _Harness(async, foreground: true);
        h.visible.value = _a;
        h.arrive(1);
        expect(h.sink.shown, isEmpty);
      });
    });

    test('a swipe forgets the chat without a call, never shows it again', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..arrive(1)
          ..arrive(2);
        h.sink.shown.remove(_a);
        h.sink.clearLog();
        h.sink.respond(const NoticeResponse.swiped(_a, upTo: 2));

        expect(h.sink.calls.where((c) => c.call != 'setBadge'), isEmpty);
        expect(h.responses, isEmpty);

        h.hear([_new(2)]);
        expect(h.sink.posts, isEmpty);

        h.arrive(3);
        expect(h.shownIds(_a), [3]);
      });
    });

    test('a newer push copy is replaced by the sync copy without alert', () {
      fakeAsync((async) {
        final h = _Harness(async)..arrive(1);
        h.sink.clearLog();
        h.hear([_new(1)]);

        expect(h.sink.posts, isEmpty);
      });
    });

    test('settings turning a kind off remove its chats', () {
      fakeAsync((async) {
        final h = _Harness(async)..arrive(1);
        h.settings.value = h.settings.value.withAccount(
          h.settings.value.account.withKind(
            ChatKind.direct,
            KindNotifySettings(mute: ChatMute.forever),
          ),
        );
        async.flushMicrotasks();

        expect(h.sink.shown, isEmpty);
      });
    });

    test('sign-out removes everything and clears the badge', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..arrive(1)
          ..arrive(2, chat: _b);
        h.notifications.clear();
        async.flushMicrotasks();

        expect(h.sink.shown, isEmpty);
        expect(h.sink.badge, 0);
        expect(h.notifications.board.value.isEmpty, isTrue);
      });
    });

    test('a sink that fails does not throw', () {
      fakeAsync((async) {
        final h = _Harness(async);
        h.sink.failure = Exception('denied');

        expect(() => h.arrive(1), returnsNormally);
      });
    });
  });

  group('grouping', () {
    test('two chats or more draw a summary, one or none take it away', () {
      fakeAsync((async) {
        final h = _Harness(async)..arrive(1);
        expect(h.sink.summary, isNull);

        h.arrive(2, chat: _b);
        expect(h.sink.summary, const NoticeSummary(messages: 3, chats: 2));

        h.hear([const SyncUpdate.readInbox(_b, maxId: 2, stillUnread: 0)]);
        expect(h.sink.summary, isNull);
      });
    });

    test('no summary where the platform has none', () {
      fakeAsync((async) {
        final h = _Harness(async, policy: NotificationPolicy.desktop)
          ..arrive(1)
          ..arrive(2, chat: _b);

        expect(h.sink.calls.where((call) => call.call == 'summarize'), isEmpty);
      });
    });

    test('past the cap the oldest chat is removed, kept on the board', () {
      fakeAsync((async) {
        final h = _Harness(async, policy: const NotificationPolicy(maxChats: 2))
          ..arrive(1)
          ..arrive(2, chat: _b)
          ..arrive(3, chat: _c);

        expect(h.sink.shown.keys.toSet(), {_b, _c});
        expect(h.sink.removals, [_a]);
        expect(h.notifications.board.value.chats, hasLength(3));
      });
    });

    test('a chat keeps the policy\'s newest notices', () {
      fakeAsync((async) {
        final h = _Harness(async);
        for (var id = 1; id <= 12; id++) {
          h.arrive(id);
        }
        expect(h.shownIds(_a), [for (var id = 3; id <= 12; id++) id]);

        final ios = _Harness(async, policy: NotificationPolicy.ios)
          ..arrive(1)
          ..arrive(2);
        expect(ios.shownIds(_a), [2]);
      });
    });

    test('one change alerts once: the newest arrival', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..hear(
            [_new(1), _new(2, _b)],
            summaries: [_summary(_a), _summary(_b)],
          );

        final alerts = {
          for (final post in h.sink.posts) post.chat.chat: post.alert,
        };
        expect(alerts[_b], const NoticeAlert.system());
        expect(alerts[_a], const NoticeAlert.none());
      });
    });
  });

  group('in front, per platform', () {
    test('Android posts on the in-app channel by the in-app settings', () {
      fakeAsync((async) {
        final h = _Harness(async, foreground: true)..arrive(1);

        expect(
          h.lastAlert,
          const NoticeAlert.inApp(
            sound: NoticeSound.standard(),
            vibrate: true,
            preview: true,
          ),
        );
      });
    });

    test('iOS shows the banner, never a system notification', () {
      fakeAsync((async) {
        final h = _Harness(
          async,
          foreground: true,
          policy: NotificationPolicy.ios,
        )..arrive(1);

        expect(h.sink.posts, isEmpty);
        final alert = h.sink.alerts.single.alert;
        expect(alert, isA<NoticeAlert$Banner>());
        alert as NoticeAlert$Banner;
        expect(alert.notice.messageId, 1);
        expect(alert.sound, const NoticeSound.standard());
        expect(alert.vibrate, isFalse);
      });
    });

    test('iOS with in-app preview off sounds without a banner', () {
      fakeAsync((async) {
        final h = _Harness(
          async,
          foreground: true,
          policy: NotificationPolicy.ios,
          settings: const NotificationSettings(
            inApp: InAppNotifySettings(vibrate: false, preview: false),
          ),
        )..arrive(1);

        expect(
          h.sink.alerts.single.alert,
          const NoticeAlert.inApp(
            sound: NoticeSound.standard(),
            vibrate: false,
            preview: false,
          ),
        );
      });
    });

    test('iOS hidden posts with the system alert', () {
      fakeAsync((async) {
        final h = _Harness(async, policy: NotificationPolicy.ios)..arrive(1);

        expect(h.lastAlert, const NoticeAlert.system());
      });
    });

    test('desktop posts with its system alert in front', () {
      fakeAsync((async) {
        final h = _Harness(
          async,
          foreground: true,
          policy: NotificationPolicy.desktop,
        )..arrive(1);

        expect(h.lastAlert, const NoticeAlert.system());
      });
    });
  });

  group('timings', () {
    test('iOS waits 2 s before a read clears, a hide clears at once', () {
      fakeAsync((async) {
        final h = _Harness(async, policy: NotificationPolicy.ios)
          ..arrive(1)
          ..hear([const SyncUpdate.readInbox(_a, maxId: 1, stillUnread: 0)]);
        async.elapse(const Duration(milliseconds: 1999));
        expect(h.sink.shown, isNotEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(h.sink.shown, isEmpty);

        final hidden = _Harness(
          async,
          policy: NotificationPolicy.ios,
          foreground: true,
        );
        hidden.notifications.foregroundChanged(foreground: false);
        hidden
          ..arrive(1)
          ..hear([const SyncUpdate.readInbox(_a, maxId: 1, stillUnread: 0)]);
        hidden.notifications
          ..foregroundChanged(foreground: true)
          ..foregroundChanged(foreground: false);
        expect(hidden.sink.shown, isEmpty);
      });
    });

    test('a read waiting for its debounce still keeps older messages out', () {
      fakeAsync((async) {
        final h = _Harness(async, policy: NotificationPolicy.ios)
          ..arrive(2)
          ..hear([const SyncUpdate.readInbox(_a, maxId: 3, stillUnread: 0)])
          ..hear([_new(3)]);
        async.elapse(const Duration(seconds: 2));

        expect(h.sink.shown, isEmpty);
      });
    });

    test('desktop sounds once per chat in 500 ms', () {
      fakeAsync((async) {
        final h = _Harness(async, policy: NotificationPolicy.desktop)
          ..arrive(1);
        expect(h.lastAlert, const NoticeAlert.system());

        async.elapse(const Duration(milliseconds: 499));
        h.arrive(2);
        expect(h.lastAlert, const NoticeAlert.none());

        h.arrive(3, chat: _b);
        expect(h.lastAlert, const NoticeAlert.system());

        async.elapse(const Duration(milliseconds: 1));
        h.arrive(4);
        expect(h.lastAlert, const NoticeAlert.system());
      });
    });

    test('web sounds once a second for every chat', () {
      fakeAsync((async) {
        final h = _Harness(
          async,
          policy: NotificationPolicy.web,
          foreground: true,
          settings: const NotificationSettings(
            inApp: InAppNotifySettings(vibrate: false),
          ),
        )..arrive(1);
        expect(
          h.lastAlert,
          const NoticeAlert.inApp(
            sound: NoticeSound.standard(),
            vibrate: false,
            preview: true,
          ),
        );

        h.arrive(2, chat: _b);
        expect(
          h.lastAlert,
          const NoticeAlert.inApp(
            sound: NoticeSound.none(),
            vibrate: false,
            preview: true,
          ),
        );

        async.elapse(const Duration(seconds: 1));
        h.arrive(3, chat: _c);
        expect(
          h.lastAlert,
          const NoticeAlert.inApp(
            sound: NoticeSound.standard(),
            vibrate: false,
            preview: true,
          ),
        );
      });
    });
  });

  group('badge', () {
    test('counts unread messages of unmuted chats by default', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..hear(
            [],
            summaries: [
              _summary(_a, unread: 3),
              _summary(_b, unread: 4, muted: true),
            ],
          );

        expect(h.sink.badge, 3);
      });
    });

    test('desktop includes muted chats, web counts chats', () {
      fakeAsync((async) {
        final summaries = [
          _summary(_a, unread: 3),
          _summary(_b, unread: 4, muted: true),
        ];
        final desktop = _Harness(async, policy: NotificationPolicy.desktop)
          ..hear([], summaries: summaries);
        final web = _Harness(async, policy: NotificationPolicy.web)
          ..hear([], summaries: summaries);

        expect(desktop.sink.badge, 7);
        expect(web.sink.badge, 1);
      });
    });

    test('an unchanged count is not set again', () {
      fakeAsync((async) {
        final h = _Harness(async)
          ..hear([], summaries: [_summary(_a, unread: 3)])
          ..hear([], summaries: [_summary(_a, unread: 3)]);

        expect(
          h.sink.calls.where((call) => call.call == 'setBadge'),
          hasLength(1),
        );
      });
    });
  });

  group('responses', () {
    test('a tap reaches the host', () {
      fakeAsync((async) {
        final h = _Harness(async)..arrive(1);
        h.sink.respond(const NoticeResponse.opened(_a, messageId: 1));

        expect(h.responses, [const NoticeResponse.opened(_a, messageId: 1)]);
      });
    });

    test('a reply delivered twice within a second acts once', () {
      fakeAsync((async) {
        final h = _Harness(async)..arrive(1);
        const reply = NoticeResponse.replied(_a, text: 'ok', toMessage: 1);
        h.sink
          ..respond(reply)
          ..respond(reply)
          ..respond(reply);
        expect(h.responses, [reply]);
        expect(h.sink.shown, isEmpty);

        async.elapse(const Duration(seconds: 1));
        h.sink.respond(reply);
        expect(h.responses, [reply, reply]);
      });
    });

    test('mark as read removes at once and reaches the host once', () {
      fakeAsync((async) {
        final h = _Harness(async, policy: NotificationPolicy.ios)
          ..arrive(1)
          ..arrive(2);
        const read = NoticeResponse.markedRead(_a, maxId: 2);
        h.sink
          ..respond(read)
          ..respond(read);

        expect(h.responses, [read]);
        expect(h.sink.shown, isEmpty);
      });
    });
  });

  group('following the sync', () {
    test('a live message posts; a catch-up\'s posts quietly', () {
      fakeAsync((async) {
        final source = FakeSyncSource(date: _start);
        final engine = SyncEngine(source: source, store: FakeSyncStore());
        final h = _Harness(async);
        final stop = h.notifications.follow(engine);
        engine.launched();
        async.flushMicrotasks();

        source.putChat(_summary(_a));
        source.append([_new(1)]);
        async.flushMicrotasks();
        expect(h.shownIds(_a), [1]);
        // The chat's summary fetched after it re-posts it quietly.
        expect(h.sink.posts.first.alert, const NoticeAlert.system());
        expect(
          h.sink.posts.skip(1).map((post) => post.alert),
          everyElement(const NoticeAlert.none()),
        );
        h.sink.clearLog();

        source.append([_new(2)], live: false);
        engine.reconnected();
        async.flushMicrotasks();
        expect(h.shownIds(_a), [1, 2]);
        expect(h.lastAlert, const NoticeAlert.none());

        stop();
        engine.dispose();
      });
    });

    test('a push while running only moves the engine', () {
      fakeAsync((async) {
        final source = FakeSyncSource(date: _start);
        final engine = SyncEngine(source: source, store: FakeSyncStore());
        final h = _Harness(async);
        h.notifications.follow(engine);
        engine.launched();
        async.flushMicrotasks();
        final asked = source.differenceRequests.length;

        source.putChat(_summary(_a));
        source.append([_new(1)], live: false);
        h.notifications.pushed(
          PushWakeUp.message(
            MessageNotice(
              chat: _a,
              messageId: 1,
              sender: const NoticeSender(name: 'Anna'),
              chatTitle: 'Chat a',
              date: _start,
              origin: NoticeOrigin.push,
            ),
            pts: source.pts,
          ),
        );
        expect(h.sink.posts, isEmpty);
        async.flushMicrotasks();

        expect(source.differenceRequests.length, asked + 1);
        expect(h.shownIds(_a), [1]);
        engine.dispose();
      });
    });
  });
}
