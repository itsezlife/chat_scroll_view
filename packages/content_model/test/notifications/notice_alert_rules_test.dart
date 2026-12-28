/// What an incoming message sounds like, by platform and state: the user's
/// choice (V-48, V-50) and the gates in front of it (V-49).
library;

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:listen/listen.dart';
import 'package:test/test.dart';

const _chat = CachedChatId('chat');

final DateTime _start = DateTime.utc(2026, 3, 5, 12);

const _android = NotificationPolicy.android;
const _ios = NotificationPolicy.ios;
const _desktop = NotificationPolicy.desktop;
const _web = NotificationPolicy.web;

const _standard = NoticeSound.standard();
const _none = NoticeSound.none();
const _bell = NoticeSound.tone(NoticeToneId('bell'));
const _bellAtHalf = NoticeSound.tone(NoticeToneId('bell'), volume: 0.5);

/// One account's notifications over a fake sink, on fake time.
final class _Device {
  _Device(
    this.async,
    this.policy, {
    NotificationSettings? settings,
    bool foreground = true,
    NoticeSoundLimit? Function(CachedChatId chat)? soundLimitOf,
  }) : settings = ValueNotifier(settings ?? policy.defaults) {
    notifications = MessageNotifications(
      sink: sink,
      policy: policy,
      settings: this.settings,
      visibleChat: visible,
      readsOnArrival: (chat) {
        expect(chat, visible.value);
        return reads;
      },
      soundLimitOf: soundLimitOf,
      activity: () => activity,
      quietModes: quietModes,
      now: () => _start.add(async.elapsed),
    )..foregroundChanged(foreground: foreground);
  }

  final FakeAsync async;
  final NotificationPolicy policy;
  final FakeNotificationSink sink = FakeNotificationSink();
  final ValueNotifier<NotificationSettings> settings;
  final ValueNotifier<CachedChatId?> visible = ValueNotifier(null);
  late final MessageNotifications notifications;
  final FakeQuietModes quietModes = FakeQuietModes();
  NoticeActivity activity = NoticeActivity.idle;

  /// Whether the open chat reads a message as it arrives.
  bool reads = true;
  int _id = 0;

  /// A message arrives in [chat]; gives the alert it made, or null when the
  /// sink was asked for none.
  NoticeAlert? arrive({
    CachedChatId chat = _chat,
    ChatKind kind = ChatKind.group,
    bool muted = false,
    bool silent = false,
    bool outgoing = false,
    bool mention = false,
    bool catchUp = false,
  }) {
    sink.clearLog();
    final id = ++_id;
    final at = _start.add(async.elapsed);
    notifications.heard(
      SyncCommit(
        state: SyncState(pts: id, date: at),
        updates: [
          SyncUpdate.newMessage(
            chat,
            CachedMessage(
              id: id,
              sender: 'Anna',
              createdAt: at,
              updatedAt: at,
              body: '',
            ),
            preview: MessagePreview.text('m$id'),
            silent: silent,
            outgoing: outgoing,
            mentionsMe: mention,
          ),
        ],
        chats: [
          ChatSummary(
            chat: chat,
            title: 'Chat',
            kind: kind,
            muted: muted,
            unreadCount: id,
          ),
        ],
        removedChats: const {},
      ),
      catchUp: catchUp,
    );
    async.flushMicrotasks();
    return switch ((sink.alerts, sink.posts)) {
      ([(:final alert, chat: _)], _) => alert,
      (_, [(chat: _, :final alert)]) => alert,
      _ => null,
    };
  }
}

/// [sound] with every in-app switch on, so the choice alone decides.
NotificationSettings _choosing(NoticeSound sound) =>
    NotificationSettings(sounds: NoticeSounds(chats: {_chat: sound}));

extension on NoticeAlert {
  /// The sound an alert carries, or null for one that has none to carry.
  NoticeSound? get sound => switch (this) {
    NoticeAlert$System(:final sound) ||
    NoticeAlert$InApp(:final sound) ||
    NoticeAlert$Banner(:final sound) => sound,
    NoticeAlert$None() || NoticeAlert$InChat() => null,
  };
}

void main() {
  group('the sound an alert carries (V-48, N-01, N-09): platform x state x '
      'choice', () {
    for (final (platform, policy, state, foreground, expected) in const [
      ('Android', _android, 'in front', true, [_standard, _none, _bell, _bell]),
      ('Android', _android, 'hidden', false, [_standard, _none, _bell, _bell]),
      (
        'iOS',
        _ios,
        'in front',
        true,
        [_standard, _standard, _standard, _standard],
      ),
      ('iOS', _ios, 'hidden', false, [_standard, _none, _bell, _bell]),
      (
        'desktop',
        _desktop,
        'in front',
        true,
        [_standard, _none, _bell, _bellAtHalf],
      ),
      (
        'desktop',
        _desktop,
        'hidden',
        false,
        [_standard, _none, _bell, _bellAtHalf],
      ),
      ('web', _web, 'in front', true, [_standard, _none, _standard, _standard]),
      ('web', _web, 'hidden', false, [_standard, _none, _standard, _standard]),
    ]) {
      for (final (index, choice) in const [
        _standard,
        _none,
        _bell,
        _bellAtHalf,
      ].indexed) {
        test('$platform, $state, $choice', () {
          fakeAsync((async) {
            final device = _Device(
              async,
              policy,
              settings: _choosing(choice),
              foreground: foreground,
            );

            expect(device.arrive()?.sound, expected[index]);
          });
        });
      }
    }

    test('a kind\'s choice sounds in its chats alone', () {
      fakeAsync((async) {
        final device = _Device(
          async,
          _android,
          settings: const NotificationSettings(
            sounds: NoticeSounds(group: _bell),
          ),
        );

        expect(device.arrive()?.sound, _bell);
        expect(
          device
              .arrive(chat: const CachedChatId('anna'), kind: ChatKind.direct)
              ?.sound,
          _standard,
        );
      });
    });

    test('a volume of 0 stays silent where volumes are not followed', () {
      fakeAsync((async) {
        final device = _Device(
          async,
          _android,
          settings: _choosing(const NoticeSound.standard(volume: 0)),
        );

        expect(device.arrive()?.sound, _none);
      });
    });

    test('a host\'s own policy: a choice followed where the preset does '
        'not', () {
      fakeAsync((async) {
        final device = _Device(
          async,
          _ios.copyWith(
            choiceInFront: NoticeSoundUse.chosen,
            choiceVolume: true,
          ),
          settings: _choosing(_bellAtHalf),
        );

        expect(device.arrive()?.sound, _bellAtHalf);
      });
    });
  });

  group('what takes the sound (V-49)', () {
    const recording = NoticeActivity(isRecording: true);
    const inCall = NoticeActivity(isInCall: true);
    const platforms = [
      ('Android', _android),
      ('iOS', _ios),
      ('desktop', _desktop),
      ('web', _web),
    ];

    for (final (platform, policy) in platforms) {
      for (final (busy, activity) in const [
        ('a recording', recording),
        ('a call', inCall),
      ]) {
        test('N-04 $platform: no sound during $busy, in front, hidden or in '
            'the open chat; heard again after it', () {
          fakeAsync((async) {
            for (final foreground in const [true, false]) {
              final device = _Device(
                async,
                policy,
                settings: const NotificationSettings(),
                foreground: foreground,
              )..activity = activity;
              expect(device.arrive()?.isAudible, isFalse);

              device.activity = NoticeActivity.idle;
              async.elapse(const Duration(minutes: 5));
              expect(device.arrive()?.isAudible, isTrue);
            }

            final open = _Device(async, policy)
              ..activity = activity
              ..visible.value = _chat;
            expect(open.arrive(), isNull);
          });
        });
      }
    }

    test('N-04 iOS: during a recording the banner still shows, and '
        'vibrates', () {
      fakeAsync((async) {
        final device = _Device(
          async,
          _ios,
          settings: const NotificationSettings(),
        )..activity = recording;

        expect(
          device.arrive(),
          isA<NoticeAlert$Banner>()
              .having((banner) => banner.sound, 'sound', _none)
              .having((banner) => banner.vibrate, 'vibrate', isTrue),
        );
      });
    });

    test('N-04 Android: during a recording the notification is posted '
        'quietly', () {
      fakeAsync((async) {
        final device = _Device(async, _android)..activity = recording;

        expect(device.arrive(), const NoticeAlert.none());
        expect(device.sink.shown, contains(_chat));
      });
    });

    test('everything gone, a banner is still a banner', () {
      fakeAsync((async) {
        final device = _Device(
          async,
          _ios.copyWith(silencing: NoticeSilencing.everything),
          settings: const NotificationSettings(),
        )..activity = recording;

        expect(
          device.arrive(),
          isA<NoticeAlert$Banner>()
              .having((banner) => banner.sound, 'sound', _none)
              .having((banner) => banner.vibrate, 'vibrate', isFalse),
        );
      });
    });

    test('a host lets notices sound during a recording', () {
      fakeAsync((async) {
        final device = _Device(
          async,
          _android.copyWith(soundsWhileRecording: true),
        )..activity = recording;
        expect(device.arrive()?.isAudible, isTrue);

        device.activity = inCall;
        expect(device.arrive()?.isAudible, isFalse);
      });
    });

    for (final (platform, policy) in platforms) {
      final silent = policy == _desktop;
      for (final mode in QuietMode.values) {
        test(
          'N-06 $platform: ${mode.name} ${silent ? 'silences' : 'is the '
                    'system\'s to obey'}',
          () {
            fakeAsync((async) {
              final device = _Device(
                async,
                policy,
                settings: const NotificationSettings(),
              )..quietModes.report({mode});
              expect(device.arrive()?.isAudible, !silent);

              device.quietModes.report(const {});
              async.elapse(const Duration(minutes: 5));
              expect(device.arrive()?.isAudible, isTrue);
            });
          },
        );
      }
    }

    test('N-06 the notification itself is still posted, without its '
        'sound', () {
      fakeAsync((async) {
        final device = _Device(async, _desktop)
          ..quietModes.report({QuietMode.locked, QuietMode.away});

        expect(device.arrive(), const NoticeAlert.system(sound: _none));
      });
    });

    test('N-06 a host picks the modes that silence', () {
      fakeAsync((async) {
        final device = _Device(
          async,
          _desktop.copyWith(quietModes: {QuietMode.presenting}),
        )..quietModes.report({QuietMode.locked});
        expect(device.arrive()?.isAudible, isTrue);

        device.quietModes.report({QuietMode.locked, QuietMode.presenting});
        async.elapse(const Duration(seconds: 1));
        expect(device.arrive()?.isAudible, isFalse);
      });
    });
  });

  group('what makes no sound to begin with (V-49, N-04): on every '
      'platform', () {
    for (final (platform, policy) in const [
      ('Android', _android),
      ('iOS', _ios),
      ('desktop', _desktop),
      ('web', _web),
    ]) {
      _Device device(FakeAsync async, {NotificationSettings? settings}) =>
          _Device(
            async,
            policy,
            settings: settings ?? const NotificationSettings(),
          );

      test('$platform: a message sent silently, in another chat or the open '
          'one', () {
        fakeAsync((async) {
          final alert = device(async).arrive(silent: true);
          if (policy == _ios) {
            // Shown nowhere else in front, so the banner is still there.
            expect(
              alert,
              isA<NoticeAlert$Banner>()
                  .having((banner) => banner.sound, 'sound', _none)
                  .having((banner) => banner.vibrate, 'vibrate', isFalse),
            );
          } else {
            expect(alert, const NoticeAlert.none());
          }

          final open = device(async)..visible.value = _chat;
          expect(open.arrive(silent: true), isNull);
        });
      });

      test('$platform: a muted chat, a muted kind, but not a mention in the '
          'muted chat', () {
        fakeAsync((async) {
          expect(device(async).arrive(muted: true), isNull);
          expect(
            device(async).arrive(muted: true, mention: true)?.isAudible,
            isTrue,
          );
          final mutedKind = device(
            async,
            settings: NotificationSettings(
              account: AccountNotifySettings(
                group: KindNotifySettings(mute: ChatMute.forever),
              ),
            ),
          );
          expect(mutedKind.arrive(), isNull);
        });
      });

      test('$platform: the user\'s own message, in any chat', () {
        fakeAsync((async) {
          expect(device(async).arrive(outgoing: true), isNull);
        });
      });

      test('$platform: what a catch-up brings', () {
        fakeAsync((async) {
          final alert = device(async).arrive(catchUp: true);
          expect(alert?.isAudible ?? false, isFalse);
        });
      });

      test('$platform: a reaction and an edit are no notices', () {
        fakeAsync((async) {
          final it = device(async)..arrive();
          it.sink.clearLog();
          it.notifications.heard(
            SyncCommit(
              state: SyncState(pts: 2, date: _start),
              updates: [
                const SyncUpdate.messageReactions(_chat, 1, null),
                SyncUpdate.editMessage(
                  _chat,
                  CachedMessage(
                    id: 1,
                    sender: 'Anna',
                    createdAt: _start,
                    updatedAt: _start,
                    body: '',
                  ),
                  preview: MessagePreview.text('edited'),
                ),
              ],
              chats: const [],
              removedChats: const {},
            ),
          );
          async.flushMicrotasks();

          expect(it.sink.alerts, isEmpty);
          expect(it.sink.posts, isEmpty);
        });
      });
    }
  });

  group('the settings (V-48, N-03)', () {
    for (final (platform, policy, inFront, hidden) in const [
      ('Android', _android, false, true),
      ('iOS', _ios, false, true),
      ('desktop', _desktop, false, false),
      ('web', _web, false, false),
    ]) {
      test('$platform: the in-app sound turned off, in front and hidden', () {
        fakeAsync((async) {
          for (final (foreground, heard) in [
            (true, inFront),
            (false, hidden),
          ]) {
            final device = _Device(
              async,
              policy,
              settings: const NotificationSettings(
                inApp: InAppNotifySettings(sound: false),
              ),
              foreground: foreground,
            );
            expect(device.arrive()?.isAudible, heard);
          }
        });
      });
    }

    test('what a new device starts with', () {
      final defaults = [
        for (final policy in const [_android, _ios, _desktop, _web])
          (
            policy.defaults.inApp.sound,
            policy.defaults.inApp.vibrate,
            policy.defaults.inApp.preview,
            policy.defaults.inChatSound,
          ),
      ];

      expect(defaults, const [
        (true, true, true, true),
        (true, false, true, true),
        (true, false, true, true),
        (false, false, true, true),
      ]);
    });
  });

  group('a message of the open chat (V-48, N-02): platform x whether it is '
      'read on arrival', () {
    for (final (platform, policy, atEnd, scrolledUp) in const [
      ('Android', _android, NoticeAlert.inChat(), NoticeAlert.inChat()),
      ('iOS', _ios, NoticeAlert.inChat(), NoticeAlert.inChat()),
      ('desktop', _desktop, null, NoticeAlert.system()),
      ('web', _web, null, null),
    ]) {
      test(platform, () {
        fakeAsync((async) {
          final device = _Device(async, policy)..visible.value = _chat;
          expect(device.arrive(), atEnd);
          expect(device.sink.shown, isEmpty);

          device.reads = false;
          expect(device.arrive(), scrolledUp);
        });
      });

      test('$platform, the app hidden: as any chat', () {
        fakeAsync((async) {
          final device = _Device(async, policy, foreground: false)
            ..visible.value = _chat;

          expect(device.arrive(), isA<NoticeAlert$System>());
          expect(device.sink.shown, contains(_chat));
        });
      });
    }

    test('desktop: one not read on arrival goes as the chat reads it', () {
      fakeAsync((async) {
        final device = _Device(async, _desktop)
          ..visible.value = _chat
          ..reads = false
          ..arrive();
        expect(device.sink.shown, contains(_chat));

        device.notifications.readHere(_chat, 1);
        async.flushMicrotasks();
        expect(device.sink.shown, isEmpty);
      });
    });
  });

  group('the limit of a busy chat (V-49, N-05)', () {
    const window = Duration(minutes: 3);
    const gap = Duration(seconds: 10);

    /// Whether each of [count] messages, [gap] apart, is heard.
    List<bool?> heard(_Device device, int count, {ChatKind? kind}) => [
      for (var i = 0; i < count; i++)
        () {
          if (i > 0) device.async.elapse(gap);
          return device.arrive(kind: kind ?? ChatKind.group)?.isAudible;
        }(),
    ];

    test('Android: a third sound of one group is dropped, whole', () {
      fakeAsync((async) {
        final device = _Device(async, _android);
        expect(heard(device, 2), [true, true]);
        async.elapse(gap);

        expect(device.arrive(), const NoticeAlert.none());
        expect(device.sink.shown[_chat]?.notices, hasLength(3));
      });
    });

    test('Android: each group is counted alone, a private chat never', () {
      fakeAsync((async) {
        final device = _Device(async, _android);
        expect(heard(device, 3), [true, true, false]);

        expect(
          device.arrive(chat: const CachedChatId('other'))?.isAudible,
          isTrue,
        );
        expect(heard(device, 4, kind: ChatKind.direct), everyElement(isTrue));
        expect(heard(device, 1, kind: ChatKind.channel), [false]);
      });
    });

    test('Android: it sounds again when the window has gone by since the '
        'last sound, a silent message not counted', () {
      fakeAsync((async) {
        final device = _Device(async, _android);
        expect(heard(device, 3), [true, true, false]);

        // The last sound was one gap ago.
        async.elapse(window - gap);
        expect(device.arrive()?.isAudible, isFalse);
        async.elapse(const Duration(milliseconds: 1));
        expect(heard(device, 3), [true, true, false]);
      });
    });

    test('Android: one a gate silenced, or with no sound chosen, uses none '
        'of it up', () {
      fakeAsync((async) {
        final device = _Device(async, _android)
          ..activity = const NoticeActivity(isRecording: true);
        expect(heard(device, 3), everyElement(isFalse));

        device
          ..activity = NoticeActivity.idle
          ..settings.value = _choosing(_none);
        expect(heard(device, 3), everyElement(isFalse));

        device.settings.value = _choosing(_bell);
        expect(heard(device, 3), [true, true, false]);
      });
    });

    for (final (platform, policy) in const [
      ('iOS', _ios),
      ('desktop', _desktop),
      ('web', _web),
    ]) {
      test('$platform has none', () {
        fakeAsync((async) {
          final device = _Device(
            async,
            policy,
            settings: const NotificationSettings(),
          );
          expect(heard(device, 5), everyElement(isTrue));
        });
      });
    }

    test('a host gives each chat its own', () {
      fakeAsync((async) {
        final device = _Device(
          async,
          _android,
          soundLimitOf: (chat) =>
              chat == _chat ? const NoticeSoundLimit(sounds: 1) : null,
        );
        expect(heard(device, 2), [true, false]);
        expect([
          for (var i = 0; i < 4; i++)
            device.arrive(chat: const CachedChatId('free'))?.isAudible,
        ], everyElement(isTrue));
      });
    });

    test('a host gives its own, or none', () {
      fakeAsync((async) {
        final once = _Device(
          async,
          _ios.copyWith(
            soundLimit: () => const NoticeSoundLimit(
              sounds: 1,
              window: Duration(seconds: 15),
              kinds: {ChatKind.direct},
            ),
          ),
        );
        expect(heard(once, 4, kind: ChatKind.direct), [
          true,
          false,
          true,
          false,
        ]);
        expect(heard(once, 2), [true, true]);

        final free = _Device(async, _android.copyWith(soundLimit: () => null));
        expect(heard(free, 5), everyElement(isTrue));
      });
    });
  });
}
