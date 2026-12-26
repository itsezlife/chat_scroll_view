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
  }) : settings = ValueNotifier(settings ?? policy.defaults) {
    notifications = MessageNotifications(
      sink: sink,
      policy: policy,
      settings: this.settings,
      visibleChat: visible,
      now: () => _start.add(async.elapsed),
    )..foregroundChanged(foreground: foreground);
  }

  final FakeAsync async;
  final NotificationPolicy policy;
  final FakeNotificationSink sink = FakeNotificationSink();
  final ValueNotifier<NotificationSettings> settings;
  final ValueNotifier<CachedChatId?> visible = ValueNotifier(null);
  late final MessageNotifications notifications;
  int _id = 0;

  /// A message arrives in [chat]; gives the alert it made, or null when the
  /// sink was asked for none.
  NoticeAlert? arrive({
    CachedChatId chat = _chat,
    ChatKind kind = ChatKind.group,
    bool muted = false,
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
          ),
        ],
        chats: [
          ChatSummary(chat: chat, title: 'Chat', kind: kind, muted: muted),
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
}
