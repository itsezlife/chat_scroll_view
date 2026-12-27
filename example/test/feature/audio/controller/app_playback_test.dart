/// The app's one player with what a chat gives it: what plays next, what the
/// bar and the system's controls say of it, and what counts as listened to.
///
/// **Seam:** `AppPlayback` over fake engines, a fake arbiter and a chat
/// source in memory.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/hint_counts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/once_settings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/spent_content.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart'
    show FakeContentOpenedReport, FakeKeyValueStore;
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeSoundArbiter;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const chat = ChatId('ann');
  const me = UserId(7);
  final sentAt = DateTime(2026, 12, 26, 10);

  late FakePlayerBackend engines;
  late FakeNowPlayingSurface system;
  late List<(CachedChatId, Set<int>)> marked;
  late _Messages source;
  late AppPlayback playback;
  late HintCounts hints;
  late DateTime now;
  late ChatPlayback opened;

  MediaItemId idOf(int message) => MediaItemId('$message.0');

  void open(
    SoundPlatform platform,
    List<ChatMessage> messages, {
    int? Function(CachedChatId chat, int message)? serverIdOf,
  }) {
    engines = FakePlayerBackend();
    system = FakeNowPlayingSurface();
    marked = [];
    hints = HintCounts();
    playback = AppPlayback(
      platform: platform,
      hasTouch: true,
      arbiter: FakeSoundArbiter(),
      backends: PlayerBackends(
        table: PlayerEngineTable.$Android,
        backends: {PlayerEngineKind.system: engines},
      ),
      memory: ChatPlaybackStore(namespace: 'playback'),
      places: FloatingMediaPlacesStore(namespace: 'floating_media'),
      spent: SpentContent(account: AccountCacheOwner.demo),
      onceSettings: OnceSettings(),
      serverIdOf: serverIdOf,
      hints: hints,
      self: () => me,
      mark: (chat, ids, at) async => marked.add((chat, ids)),
      report: FakeContentOpenedReport(),
      now: () => now,
      surface: () => system,
      words: () => ChromeStringsL10n.of(
        lookupAppLocalizations(const Locale('en')),
      ).player!,
    );
    source = _Messages(messages)
      ..seedBoundaries(oldestKnownId: 1, newestKnownId: messages.length);
    opened = playback.open(chat, source);
  }

  setUp(() => now = sentAt);

  setUp(
    () => open(SoundPlatform.android, [
      _message(1, MediaItemKind.voice, sentAt),
      _message(2, MediaItemKind.voice, sentAt),
      _message(3, MediaItemKind.audio, sentAt, sender: me),
    ]),
  );
  void close() {
    opened.close();
    playback.dispose();
    source.dispose();
  }

  tearDown(close);

  Future<void> read() async {
    // As the viewport asks for its rows, and builds them.
    // ignore: invalid_use_of_internal_member
    source.requestChunks(0, 0);
    await pumpEventQueue();
    for (var id = 1; id <= source.newestKnownId!; id++) {
      opened.shows(id, (source.getMessage(id)! as ChatMessage$User).media);
    }
  }

  PlaybackSlotState voice() => playback.player.voice.state.value;

  test('a voice of the chat plays, and the bar and the system say who sent '
      'it', () async {
    await read();
    opened.items.toggle(idOf(1));
    await pumpEventQueue();

    expect(voice(), isA<PlaybackSlotState$Playing>());
    final facts = playback.factsOf(voice().item!).value;
    expect(facts?.sender, 'Ann');
    expect(facts?.isOwn, isFalse);
    expect(facts?.sentAt, sentAt);
    expect(playback.bar.value, isA<PlayerBarState$Shown>());
    expect(
      system.shown.last,
      isA<NowPlayingState$Shown>().having(
        (state) => state.details,
        'details',
        const NowPlayingDetails(title: 'Ann', performer: 'Voice message'),
      ),
    );
  });

  test('a voice heard to its end goes on to the next', () async {
    await read();
    opened.items.toggle(idOf(1));
    await pumpEventQueue();
    engines.live.last.advance(const Duration(seconds: 61));
    await pumpEventQueue();

    expect(voice().item?.key.id, '${idOf(2)}');
  });

  test('a voice of someone else is listened to once it plays; the row hears '
      'it', () async {
    await read();
    expect(opened.isOpened(1), isFalse);
    var told = 0;
    playback.openedContent.addListener(() => told++);

    opened.items.toggle(idOf(1));
    await pumpEventQueue();

    expect(marked, hasLength(1));
    expect(marked.single.$1, chat);
    expect(marked.single.$2, {1});
    expect(opened.isOpened(1), isTrue);
    expect(told, 1);
  });

  test('what plays goes on when its chat is left, and the bar leads there '
      'through the app', () async {
    await read();
    final gone = <Object>[];
    playback.goes = gone.add;
    final revealed = <int>[];
    opened.reveal = revealed.add;
    opened.items.toggle(idOf(2));
    await pumpEventQueue();

    playback.bar.open();
    expect(revealed, [2]);
    expect(gone, isEmpty);

    opened.close();
    expect(voice(), isA<PlaybackSlotState$Playing>());
    playback.bar.open();
    expect(revealed, [2]);
    expect(gone, hasLength(1));
  });

  test('with no chat and no bar on the screen the system still pauses and '
      'plays', () async {
    await read();
    opened.items.toggle(idOf(1));
    await pumpEventQueue();
    opened.close();

    system.press(const NowPlayingCommand.pause());
    await pumpEventQueue();
    expect(voice(), isA<PlaybackSlotState$Paused>());
    system.press(const NowPlayingCommand.play());
    await pumpEventQueue();
    expect(voice(), isA<PlaybackSlotState$Playing>());
  });

  test('a chat opened for a message goes to it, once', () async {
    playback.revealOnceOpen(chat, 2);
    final revealed = <int>[];
    opened
      ..reveal = revealed.add
      ..arrived()
      ..arrived();
    expect(revealed, [2]);
  });

  test('a desktop opens every copy of a voice someone sent that is not opened '
      'yet', () async {
    close();
    open(SoundPlatform.desktop, [
      _message(1, MediaItemKind.voice, sentAt, sound: 'same'),
      _message(2, MediaItemKind.voice, sentAt),
      _message(3, MediaItemKind.voice, sentAt, sound: 'same'),
      _message(4, MediaItemKind.voice, sentAt, sound: 'same', sender: me),
      _message(5, MediaItemKind.voice, sentAt, sound: 'same', opened: true),
    ]);
    await read();
    opened.items.toggle(idOf(1));
    await pumpEventQueue();
    expect(marked.expand((mark) => mark.$2).toSet(), {1, 3});
  });

  test(
    'the bar names the group a voice was sent to, and no other chat',
    () async {
      for (final (kind, group) in [
        (ChatDeliveryKind.group, 'Crew'),
        (ChatDeliveryKind.privateChat, null),
        (ChatDeliveryKind.channel, null),
        (ChatDeliveryKind.savedMessages, null),
      ]) {
        close();
        open(SoundPlatform.android, [_message(1, MediaItemKind.voice, sentAt)]);
        opened.peer = (name: 'Crew', kind: kind);
        await read();
        opened.items.toggle(idOf(1));
        await pumpEventQueue();
        expect(
          playback.factsOf(voice().item!).value?.group,
          group,
          reason: '$kind',
        );
      }
    },
  );

  group('the full player', () {
    PlaybackItem track() => playback.player.music.state.value.item!;
    Future<void> play() async {
      await read();
      opened.items.toggle(idOf(3));
      await pumpEventQueue();
    }

    test('leads to the message of its track, out of its way first', () async {
      await play();
      final did = <Object>[];
      playback.closesFull = () => did.add('closed');
      opened.reveal = did.add;
      expect(playback.full.actionsOf(track()), {FullPlayerAction.showInChat});
      playback.full.act(FullPlayerAction.showInChat);
      expect(did, ['closed', 3]);
    });

    test('offers what the chat does with a track, for as long as it is '
        'there', () async {
      await play();
      final actions = _Actions();
      addTearDown(actions.changes.dispose);
      opened.actions = actions;
      Set<FullPlayerAction> shown() =>
          (playback.full.value as FullPlayerState$Open).actions;
      expect(shown(), FullPlayerAction.values.toSet());

      playback.full.act(FullPlayerAction.save);
      expect(actions.done, [(FullPlayerAction.save, 3, idOf(3))]);

      actions.offered = {FullPlayerAction.share};
      actions.changes.value++;
      expect(shown(), {FullPlayerAction.share, FullPlayerAction.showInChat});

      opened.close();
      expect(shown(), {FullPlayerAction.showInChat});
    });
  });

  test(
    'what was spent is not kept once the account says it was opened',
    () async {
      final storage = FakeKeyValueStore();
      await playback.spent.load(storage);
      playback.spent
        ..add(chat, 1)
        ..add(chat, 2);
      final next = _message(
        1,
        MediaItemKind.voice,
        sentAt,
        opened: true,
        lifetime: MediaLifetime.once,
      );
      expect(playback.entriesOf(chat, next), isEmpty);
      await pumpEventQueue();
      final later = SpentContent(account: AccountCacheOwner.demo);
      addTearDown(later.dispose);
      await later.load(storage);
      expect([later.has(chat, 1), later.has(chat, 2)], [false, true]);
    },
  );

  test("what was spent is known by the server's id: a row numbered as it, not "
      'sent yet, is not gone', () {
    ChatMessage once(int id) =>
        _message(id, MediaItemKind.voice, sentAt, lifetime: MediaLifetime.once);
    close();
    // The row 1 waits to be sent, and the row 2 is the server's 1.
    open(SoundPlatform.android, [
      once(1),
      once(2),
    ], serverIdOf: (_, row) => row == 1 ? null : row - 1);
    playback.spent.add(chat, 1);
    bool isGone(ChatMessage message) =>
        playback.isGone(chat, message as ChatMessage$User);
    expect([isGone(once(1)), isGone(once(2))], [false, true]);
  });

  group('a photo that stays 10 seconds', () {
    const lifetime = MediaLifetime.seconds(10);
    late DateTime openedAt;
    setUp(() => openedAt = sentAt);

    ChatMessage$User photo({DateTime? openedAt, bool opened = false}) =>
        _message(
              1,
              MediaItemKind.photo,
              sentAt,
              lifetime: lifetime,
              opened: opened,
              openedAt: openedAt,
            )
            as ChatMessage$User;

    for (final (what, message, after, isGone, isCounting) in [
      ('not opened', photo, 60, false, false),
      ('opened somewhere', () => photo(openedAt: openedAt), 9, false, true),
      ('its time is over', () => photo(openedAt: openedAt), 10, true, false),
      ('nobody knows when', () => photo(opened: true), 0, true, false),
    ]) {
      test('$what: ${isGone ? 'gone' : 'there'}', () {
        now = sentAt.add(Duration(seconds: after));
        expect(playback.isGone(chat, message()), isGone);
        expect(
          playback.countdownOf(chat, message()),
          isCounting ? isNotNull : isNull,
        );
      });
    }

    testWidgets('its end is told whether or not anything is open', (
      tester,
    ) async {
      var told = 0;
      playback.goneChanges.addListener(() => told++);
      final message = photo(openedAt: openedAt);
      expect(playback.isGone(chat, message), isFalse);
      now = sentAt.add(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
      expect(told, 1);
      expect(playback.isGone(chat, message), isTrue);
    });

    test('opened here it counts by the device, which knows the length of a '
        'video too', () {
      final here = MediaCountdown(
        endsAt: sentAt.add(const Duration(seconds: 30)),
        total: const Duration(seconds: 30),
      );
      playback.spent.count(chat, 1, here);
      final message = photo(openedAt: openedAt);
      now = sentAt.add(const Duration(seconds: 20));
      expect(playback.countdownOf(chat, message), here);
      expect(playback.isGone(chat, message), isFalse);
      now = sentAt.add(const Duration(seconds: 30));
      expect(playback.isGone(chat, message), isTrue);
    });

    test('being looked at starts its time, which is kept; the viewer gets what '
        'is left', () async {
      close();
      open(SoundPlatform.android, [photo()]);
      await read();
      final request = opened.onceOf(idOf(1))!;
      expect(request.countdown, isNull);
      await playback.once!.open(request);
      playback.once!.arrived();
      await pumpEventQueue();
      expect(marked.single.$2, {1});
      playback.once!
        ..close()
        ..left();
      now = sentAt.add(const Duration(seconds: 4));
      expect(playback.isGone(chat, photo()), isFalse);
      expect(
        opened.onceOf(idOf(1))!.countdown?.leftAt(now),
        const Duration(seconds: 6),
      );
      expect(opened.countdownOf(1)?.countdown.secondsAt(now), 6);
      now = sentAt.add(const Duration(seconds: 10));
      expect(opened.onceOf(idOf(1)), isNull);
      expect(opened.isSpent(1), isTrue);
    });
  });

  test('an open chat may refuse to let what plays be closed', () async {
    await read();
    opened
      ..mayLeave = (() => false)
      ..items.toggle(idOf(1));
    await pumpEventQueue();

    playback.bar.close();
    await pumpEventQueue();
    expect(voice(), isA<PlaybackSlotState$Playing>());

    opened.mayLeave = null;
    playback.bar.close();
    await pumpEventQueue();
    expect(voice(), isA<PlaybackSlotState$Empty>());
  });
}

ChatMessage _message(
  int id,
  MediaItemKind kind,
  DateTime at, {
  UserId? sender,
  String? sound,
  bool opened = false,
  DateTime? openedAt,
  MediaLifetime lifetime = MediaLifetime.none,
}) {
  final message = ChatMessage$User(
    id: id,
    sender: 'Ann',
    senderId: sender,
    createdAt: at,
    updatedAt: at,
    content: '',
    hasMedia: true,
    media: [
      MediaItem(
        id: MediaItemId('$id.0'),
        kind: kind,
        lifetime: lifetime,
        descriptor: ContentDescriptor(
          key: ContentKey.document(sound ?? 'sound-$id'),
          duration: const Duration(seconds: 60),
          mimeType: 'audio/ogg',
        ),
      ),
    ],
  );
  return opened || openedAt != null
      ? message.withContentOpened(at: openedAt)
      : message;
}

final class _Messages extends ChatDataSource {
  _Messages(this._messages);

  final List<ChatMessage> _messages;

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => [
    for (final message in _messages)
      if (message.id >= fromId && message.id <= toId) message,
  ];
}

final class _Actions implements ChatTrackActions {
  Set<FullPlayerAction> offered = {
    FullPlayerAction.forward,
    FullPlayerAction.share,
    FullPlayerAction.save,
  };
  final List<(FullPlayerAction, int, MediaItemId)> done = [];

  @override
  final ValueNotifier<int> changes = ValueNotifier(0);

  @override
  Set<FullPlayerAction> of(int message, MediaItem item) => offered;

  @override
  void act(FullPlayerAction action, int message, MediaItem item) =>
      done.add((action, message, item.id));
}
