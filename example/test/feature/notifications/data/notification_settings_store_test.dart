import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_server.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server that keeps the settings and counts its calls.
final class _Server implements NotifySettingsServer {
  AccountNotifySettings settings = AccountNotifySettings.standard;
  final List<String> calls = [];
  bool refuse = false;

  @override
  Future<AccountNotifySettings> get() async {
    calls.add('get');
    return settings;
  }

  @override
  Future<AccountNotifySettings> set(
    ChatKind kind,
    KindNotifySettings value,
  ) async {
    calls.add('set ${kind.name}');
    if (refuse) throw StateError('refused');
    return settings = settings.withKind(kind, value);
  }

  @override
  Future<AccountNotifySettings> reset() async {
    calls.add('reset');
    return settings = AccountNotifySettings.standard;
  }
}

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

  Future<NotificationSettingsStore> load() =>
      NotificationSettingsStore.load(storage, defaults: defaults);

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

  test('a refused write keeps the device copy until the next answer', () async {
    final store = await load();
    addTearDown(store.dispose);
    store.connect(server);
    await pumpEventQueue();
    server.refuse = true;

    await store.setKind(
      ChatKind.direct,
      const KindNotifySettings(preview: false),
    );

    expect(store.value.value.forKind(ChatKind.direct).preview, isFalse);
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
