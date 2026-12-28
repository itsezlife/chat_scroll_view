/// The notification settings over a server that is slow, not reached or
/// refuses: what the settings screen shows, and what the server keeps.
///
/// **Seam:** `NotificationSettingsStore` over the in-process server's
/// requests.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';

const _quiet = KindNotifySettings(preview: false);

/// The user's device beside the account's server.
final class _Rig {
  _Rig._(this.server, this.monitor, this.backend);

  static Future<_Rig> open() async {
    final monitor = ConnectionMonitor(network: true);
    final server = ChatServer$Fake(seed: TestAccount.seed);
    return _Rig._(
      server,
      monitor,
      await AccountBackend$Fake.open(
        server: server,
        draftOf: (_) async => null,
        monitor: monitor,
        media: OutgoingMedia(),
        describe: (_) => null,
        ids: LocalIdStore(FakeKeyValueStore()),
      ),
    );
  }

  final ChatServer$Fake server;
  final ConnectionMonitor monitor;
  final AccountBackend$Fake backend;
  final FakeKeyValueStore storage = FakeKeyValueStore();

  NotifySettingsServer get settings => backend.notifySettings;

  /// A launch of the app: the settings the device keeps, over the server.
  Future<NotificationSettingsStore> launch() async =>
      await NotificationSettingsStore.load(
          storage,
          account: AccountCacheOwner.demo,
          defaults: const NotificationSettings(),
        )
        ..connect(settings, reachable: backend.reachable);

  void dispose() {
    backend.dispose();
    server.dispose();
    monitor.dispose();
  }
}

extension on NotificationSettingsStore {
  bool previews(ChatKind kind) => value.value.forKind(kind).preview;
}

void main() {
  /// [body] with a rig, in fake time.
  void inTime(String name, Future<void> Function(_Rig rig) body) =>
      test(name, () {
        fakeAsync((time) {
          Object? failure;
          StackTrace? at;
          var done = false;
          late final _Rig rig;
          _Rig.open()
              .then((opened) => body(rig = opened))
              .then<void>(
                (_) => done = true,
                onError: (Object error, StackTrace stackTrace) {
                  failure = error;
                  at = stackTrace;
                },
              );
          for (var i = 0; i < 100 && !done && failure == null; i++) {
            time.elapse(const Duration(seconds: 1));
          }
          if (failure case final failure?)
            Error.throwWithStackTrace(failure, at!);
          expect(done, isTrue, reason: 'the test ended');
          rig.dispose();
          time.flushTimers();
        });
      });

  inTime('slow: a change shows at once and stays while the server is asked', (
    rig,
  ) async {
    rig.server.requests.latency = const Duration(seconds: 5);
    final store = await rig.launch();
    final shown = <bool>[];
    store.value.addListener(() => shown.add(store.previews(ChatKind.group)));

    final answered = store.setKind(ChatKind.group, _quiet);
    expect(store.previews(ChatKind.group), isFalse);
    await answered;
    await Future<void>.delayed(const Duration(seconds: 10));

    expect(shown, [false], reason: 'the first read\'s answer is older');
    expect((await rig.settings.get()).group, _quiet);
    store.dispose();
  });

  inTime('not reached: a change made offline is the server\'s at the next '
      'launch', (rig) async {
    final store = await rig.launch();
    rig.monitor.networkChanged(online: false);
    await store.setKind(ChatKind.group, _quiet);
    expect(store.previews(ChatKind.group), isFalse);
    store.dispose();

    rig.monitor.networkChanged(online: true);
    await Future<void>.delayed(const Duration(seconds: 30));
    final next = await rig.launch();
    await Future<void>.delayed(const Duration(seconds: 1));

    expect(next.previews(ChatKind.group), isFalse);
    expect((await rig.settings.get()).group, _quiet);
    next.dispose();
  });

  inTime('not reached: a change made offline is sent when the server is '
      'reached again, over what another device set of the others', (rig) async {
    final store = await rig.launch();
    await Future<void>.delayed(const Duration(seconds: 1));
    rig.monitor.networkChanged(online: false);
    await store.setKind(ChatKind.group, _quiet);
    await store.setKind(ChatKind.group, KindNotifySettings.standard);
    await store.setKind(ChatKind.group, _quiet);
    rig.monitor.networkChanged(online: true);
    await rig.settings.set(ChatKind.channel, _quiet);
    await Future<void>.delayed(const Duration(seconds: 30));

    final kept = await rig.settings.get();
    expect((kept.group, kept.channel), (_quiet, _quiet));
    expect(store.value.value.account, kept);
    store.dispose();
  });

  inTime('not reached: a reset made offline is the server\'s later', (
    rig,
  ) async {
    final store = await rig.launch();
    await store.setKind(ChatKind.group, _quiet);
    rig.monitor.networkChanged(online: false);
    await store.reset();
    rig.monitor.networkChanged(online: true);
    await Future<void>.delayed(const Duration(seconds: 30));

    expect(await rig.settings.get(), AccountNotifySettings.standard);
    expect(store.value.value.account, AccountNotifySettings.standard);
    store.dispose();
  });

  inTime('a burst of changes ends at the last one, on the device and the '
      'server', (rig) async {
    rig.server.requests.latency = const Duration(seconds: 1);
    final store = await rig.launch();
    for (var i = 0; i < 5; i++) {
      unawaited(
        store.setKind(
          ChatKind.group,
          i.isEven ? _quiet : KindNotifySettings.standard,
        ),
      );
    }
    await Future<void>.delayed(const Duration(seconds: 20));

    expect((await rig.settings.get()).group, _quiet);
    expect(store.previews(ChatKind.group), isFalse);
    store.dispose();
  });

  inTime('refused: a change shows, then the server\'s setting is back', (
    rig,
  ) async {
    final store = await rig.launch();
    await store.setKind(ChatKind.group, _quiet);
    rig.server.requests.refusals[ChatServerRequest.changeNotifySettings] =
        'not_allowed';

    final answered = store.setKind(ChatKind.group, KindNotifySettings.standard);
    expect(store.previews(ChatKind.group), isTrue);
    await answered;

    expect(store.previews(ChatKind.group), isFalse);
    store.dispose();
  });

  inTime('a read that is refused leaves what the device keeps', (rig) async {
    final store = await rig.launch();
    await store.setKind(ChatKind.group, _quiet);
    store.dispose();
    rig.server.requests.refusals[ChatServerRequest.notifySettings] = 'no';

    final next = await rig.launch();
    await Future<void>.delayed(const Duration(seconds: 1));

    expect(next.previews(ChatKind.group), isFalse);
    next.dispose();
  });
}
