import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server that keeps the settings and counts its calls.
final class _Server implements NotifySettingsServer {
  AccountNotifySettings settings = AccountNotifySettings.standard;
  final List<String> calls = [];

  /// Where a test holds the answers back: each call's, by what [calls] names
  /// it, answered as it was when the server handled it.
  final Map<String, Completer<void>> held = {};

  /// What a call named so fails with.
  final Map<String, Exception> failures = {};

  Future<AccountNotifySettings> _answer(String call) async {
    final answer = settings;
    if (failures[call] case final failure?) throw failure;
    await held[call]?.future;
    return answer;
  }

  @override
  Future<AccountNotifySettings> get() async {
    calls.add('get');
    return _answer('get');
  }

  @override
  Future<AccountNotifySettings> set(
    ChatKind kind,
    KindNotifySettings value,
  ) async {
    calls.add('set ${kind.name}');
    settings = settings.withKind(kind, value);
    return _answer('set ${kind.name}');
  }

  @override
  Future<AccountNotifySettings> reset() async {
    calls.add('reset');
    return settings = AccountNotifySettings.standard;
  }
}

const _quiet = KindNotifySettings(preview: false);

void main() {
  late FakeKeyValueStore storage;
  late _Server server;
  const defaults = NotificationSettings(
    inApp: InAppNotifySettings(vibrate: false),
  );

  setUp(() {
    storage = FakeKeyValueStore();
    server = _Server();
  });

  Future<NotificationSettingsStore> load([
    AccountCacheOwner account = AccountCacheOwner.demo,
  ]) => NotificationSettingsStore.load(
    storage,
    account: account,
    defaults: defaults,
  );

  test('what is kept on devices is read, and written the same', () async {
    const account =
        '{"direct":{"muted_until":null,"preview":true},'
        '"group":{"muted_until":4102444800,"preview":false},'
        '"channel":{"muted_until":null,"preview":true}}';
    const device =
        '{"sound":true,"vibrate":true,"preview":true,"inChatSound":false,'
        '"badgeMuted":false,"badgeMessages":true}';
    Future<void> keep(String key, String value) => storage.write(
      NotificationSettingsStore.namespace,
      key,
      StoredValue(value, version: 1),
    );
    Future<String?> kept(String key) async =>
        (await storage.read(NotificationSettingsStore.namespace, key))?.value;
    await keep('account', account);
    await keep('device', device);

    final store = await load();

    expect(store.value.value.inChatSound, isFalse);
    final group = store.value.value.account.group;
    expect((group.mute.until, group.preview), (DateTime.utc(2100), false));

    // There and back: each part is written as it was.
    await store.setKind(ChatKind.group, KindNotifySettings.standard);
    await store.setKind(ChatKind.group, group);
    await store.setInChatSound(on: true);
    await store.setInChatSound(on: false);
    await pumpEventQueue();
    expect(await kept('account'), account);
    expect(await kept('device'), device);

    // An account's part that does not read leaves the device's.
    await keep('account', '[]');
    final again = await load();
    expect(again.value.value.inChatSound, isFalse);
    expect(again.value.value.account, AccountNotifySettings.standard);
  });

  test('starts at the defaults, then at what was kept', () async {
    final first = await load();
    expect(first.value.value, defaults);

    await first.setInApp(const InAppNotifySettings(sound: false));
    await first.setBadge(const BadgeSettings(includeMuted: true));
    await first.setKind(
      ChatKind.group,
      const KindNotifySettings(preview: false),
    );
    first.dispose();

    final second = await load();
    addTearDown(second.dispose);
    expect(second.value.value.inApp.sound, isFalse);
    expect(second.value.value.badge.includeMuted, isTrue);
    expect(second.value.value.forKind(ChatKind.group).preview, isFalse);
  });

  test('a kind shows at once and goes to the server; the server answers '
      'what it keeps', () async {
    final store = await load();
    addTearDown(store.dispose);
    store.connect(server);
    await pumpEventQueue();

    final write = store.setKind(
      ChatKind.channel,
      KindNotifySettings(mute: ChatMute.forever),
    );
    expect(
      store.value.value.forKind(ChatKind.channel).mute,
      ChatMute.forever,
      reason: 'shown before the server answers',
    );
    await write;

    expect(server.calls, ['get', 'set channel']);
    expect(server.settings.channel.mute, ChatMute.forever);
  });

  test(
    'answers out of order: an older one never undoes a newer change',
    () async {
      final store = await load();
      addTearDown(store.dispose);
      store.connect(server);
      await pumpEventQueue();

      // Each answer carries every kind, as the server had them then.
      server.held['set group'] = Completer();
      final group = store.setKind(ChatKind.group, _quiet);
      await pumpEventQueue();
      final channel = store.setKind(ChatKind.channel, _quiet);
      await pumpEventQueue();
      server.held.remove('set group')!.complete();
      await [group, channel].wait;
      await pumpEventQueue();

      expect(server.settings.channel, _quiet);
      expect(store.value.value.account, server.settings);
    },
  );

  test('a read answered after a change is older than it', () async {
    server.held['get'] = Completer();
    final store = await load();
    addTearDown(store.dispose);
    store.connect(server);
    await pumpEventQueue();

    final set = store.setKind(ChatKind.group, _quiet);
    await pumpEventQueue();
    server.held.remove('get')!.complete();
    await set;
    await pumpEventQueue();

    expect(store.value.value.account.group, _quiet);
    expect(store.value.value.account, server.settings);
  });

  test('a read the server was not reached for is asked again as the link is '
      'back; a refused one is not', () async {
    final link = ValueNotifier(true);
    addTearDown(link.dispose);
    final store = await load();
    addTearDown(store.dispose);
    server
      ..settings = server.settings.withKind(ChatKind.group, _quiet)
      ..failures['get'] = const NotifySettingsUnreachable();
    store.connect(server, reachable: link);
    await pumpEventQueue();
    expect(server.calls, ['get']);

    server.failures['get'] = const FormatException('refused');
    link
      ..value = false
      ..value = true;
    await pumpEventQueue();
    expect(server.calls, ['get', 'get']);

    server.failures.clear();
    link
      ..value = false
      ..value = true;
    await pumpEventQueue();
    expect(server.calls, ['get', 'get']);
  });

  group('an account whose changes did not reach its server', () {
    // One launch on [account], its server not reached.
    Future<void> changeOffline(AccountCacheOwner account) async {
      final store = await load(account);
      server.failures['set group'] = const NotifySettingsUnreachable();
      server.failures['get'] = const NotifySettingsUnreachable();
      store.connect(server);
      await store.setKind(ChatKind.group, _quiet);
      await pumpEventQueue();
      store.dispose();
      server
        ..failures.clear()
        ..calls.clear();
    }

    const ada = AccountCacheOwner('backend:a', user: 1);

    for (final (what, next, sent) in [
      ('the same account', ada, true),
      ('its user not known yet', const AccountCacheOwner('backend:a'), true),
      ('another user', const AccountCacheOwner('backend:a', user: 2), false),
      ('another server', AccountCacheOwner.demo, false),
    ]) {
      test('$what: ${sent ? 'sent' : 'neither sent nor shown'}', () async {
        await changeOffline(ada);

        final store = await load(next);
        addTearDown(store.dispose);
        expect(
          store.value.value.account.group,
          sent ? _quiet : KindNotifySettings.standard,
        );
        store.connect(server);
        await pumpEventQueue();
        expect(server.calls, [if (sent) 'set group', 'get']);
      });
    }

    test('kept by a build that did not say whose they are: not sent', () async {
      await storage.write(
        NotificationSettingsStore.namespace,
        'unsent',
        const StoredValue('group', version: 1),
      );
      final store = await load();
      addTearDown(store.dispose);
      store.connect(server);
      await pumpEventQueue();
      expect(server.calls, ['get']);
    });
  });

  group('the chosen sounds', () {
    const chosen = NoticeSounds(
      group: NoticeSound.none(),
      chats: {
        CachedChatId('crew'): NoticeSound.tone(
          NoticeToneId('bell'),
          volume: 0.5,
        ),
      },
    );
    const mine = AccountCacheOwner('backend:here', user: 1);

    test('survive a restart, with the server none the wiser', () async {
      final first = await load(mine);
      await pumpEventQueue();
      await first.setSounds(chosen);
      first.dispose();

      final second = await load(mine);
      addTearDown(second.dispose);

      expect(second.value.value.sounds, chosen);
      expect(server.calls, isEmpty);
    });

    test(
      "are the account's: another one's are neither read nor kept",
      () async {
        final first = await load(mine);
        await pumpEventQueue();
        await first.setSounds(chosen);
        first.dispose();

        final other = await load(
          const AccountCacheOwner('backend:here', user: 2),
        );
        await pumpEventQueue();
        expect(other.value.value.sounds, const NoticeSounds());
        other.dispose();

        final back = await load(mine);
        addTearDown(back.dispose);
        expect(back.value.value.sounds, const NoticeSounds());
      },
    );

    test('that do not read leave the rest of the settings', () async {
      final first = await load(mine);
      await pumpEventQueue();
      await first.setInChatSound(on: false);
      await first.setKind(ChatKind.group, _quiet);
      await storage.write(
        NotificationSettingsStore.namespace,
        'sounds',
        const StoredValue('{"group":{"sound":"tone"}}', version: 1),
      );
      first.dispose();

      final second = await load(mine);
      addTearDown(second.dispose);

      expect(second.value.value.sounds, const NoticeSounds());
      expect(second.value.value.inChatSound, isFalse);
      expect(second.value.value.forKind(ChatKind.group), _quiet);
    });

    test('go back to the app sound with a reset, for good', () async {
      final first = await load(mine);
      await pumpEventQueue();
      await first.setSounds(chosen);
      await first.reset();
      first.dispose();

      final second = await load(mine);
      addTearDown(second.dispose);

      expect(second.value.value.sounds, const NoticeSounds());
    });
  });

  test('reset puts the device and the account back', () async {
    final store = await load();
    addTearDown(store.dispose);
    store.connect(server);
    await store.setInChatSound(on: false);
    await store.setKind(
      ChatKind.group,
      KindNotifySettings(mute: ChatMute.forever),
    );

    await store.reset();

    expect(store.value.value, defaults);
    expect(server.calls.last, 'reset');
    final reloaded = await load();
    addTearDown(reloaded.dispose);
    expect(reloaded.value.value, defaults);
  });
}
