/// The moments of a chat's messages: sent, received in the open chat, a
/// notice of another, by platform; the switches in front of the sink; and
/// everything a host replaces.
///
/// **Seam:** `ChatCuePolicy`, `ChatCues`, `ChatNoticeCueSink`,
/// `ChatUiCues.gate`.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _System = ({TargetPlatform platform, bool web});

const _System _android = (platform: TargetPlatform.android, web: false);
const _System _iOS = (platform: TargetPlatform.iOS, web: false);
const _System _desktop = (platform: TargetPlatform.windows, web: false);
const _System _web = (platform: TargetPlatform.windows, web: true);
const List<_System> _systems = [_android, _iOS, _desktop, _web];

void main() {
  const sentSlot = ChromeSoundSlot.sent;
  const receivedSlot = ChromeSoundSlot.received;
  const noticeSlot = ChromeSoundSlot.notice;
  const trembles = ChromeHapticKind.notification;
  const chat = CachedChatId('chat');
  final notice = MessageNotice(
    chat: chat,
    messageId: 1,
    sender: const NoticeSender(name: 'Anna'),
    chatTitle: 'Chat',
    date: DateTime.utc(2026),
    preview: MessagePreview.text('hi'),
  );
  final notices = ChatNotices(chat: chat, title: 'Chat', notices: [notice]);

  late RecordingChromeCueSink heard;
  late FakeNotificationSink drawn;
  late Duration now;
  late bool recording;
  setUp(() {
    heard = RecordingChromeCueSink();
    drawn = FakeNotificationSink();
    now = Duration.zero;
    recording = false;
  });

  ChatCues cues(
    _System system, {
    ChatCuePolicy? policy,
    ChromeCueTable? table,
    ChromeCueSink? sink,
  }) => ChatCues(
    policy:
        policy ?? ChatCuePolicy.forPlatform(system.platform, web: system.web),
    door: ChromeCues(
      table:
          table ?? ChromeCueTable.forPlatform(system.platform, web: system.web),
      sink: sink ?? heard,
      isRecording: () => recording,
      now: () => now,
    ),
  );

  String name(_System system) =>
      system.web ? 'a browser' : system.platform.name;

  // --- Sent ------------------------------------------------------------------

  // system, three in 90 ms, one while recording, one in a chat that is not
  // open, one sent silently.
  const ticks = [
    (_android, 1, 0, 0, 0),
    (_iOS, 3, 1, 0, 0),
    (_desktop, 0, 0, 0, 0),
    (_web, 1, 1, 1, 1),
  ];
  for (final (system, burst, whileRecording, elsewhere, silent) in ticks) {
    group('V-45 S-01 A-23 sent on ${name(system)}:', () {
      test('three inside the gap sound $burst', () {
        final chat = cues(system);
        for (final at in const [0, 45, 90]) {
          now = Duration(milliseconds: at);
          chat.sent(isOpen: true);
        }
        expect(heard.sounds, List.filled(burst, sentSlot));
        expect(heard.haptics, isEmpty);
      });

      test('while the microphone records', () {
        recording = true;
        cues(system).sent(isOpen: true);
        expect(heard.sounds, hasLength(whileRecording));
      });

      test('in a chat that is not open', () {
        cues(system).sent(isOpen: false);
        expect(heard.sounds, hasLength(elsewhere));
      });

      test('silently', () {
        cues(system).sent(isOpen: true, isSilent: true);
        expect(heard.sounds, hasLength(silent));
      });
    });
  }

  // --- Arrived ---------------------------------------------------------------

  const inApp = NoticeAlert.inApp(
    sound: NoticeSound.standard(),
    vibrate: true,
    preview: true,
  );
  const quietly = NoticeAlert.inApp(
    sound: NoticeSound.none(),
    vibrate: false,
    preview: true,
  );

  // system, the open chat's sound, a notice's, whether a posted one is the
  // app's to play.
  const arrivals = [
    (_android, receivedSlot, noticeSlot, trembles, false),
    (_iOS, noticeSlot, noticeSlot, trembles, false),
    (_desktop, null, noticeSlot, null, false),
    (_web, null, noticeSlot, trembles, true),
  ];
  for (final (system, open, other, haptic, playsPosted) in arrivals) {
    group('V-45 V-48 on ${name(system)}:', () {
      late ChatNoticeCueSink sink;
      setUp(() => sink = ChatNoticeCueSink(drawn, cues: cues(system)));

      test('S-02 N-02 a message in the open chat is a moment, and nothing '
          'else hears of it', () async {
        await sink.alert(const NoticeAlert.inChat(), chat: chat);
        expect(heard.sounds, [?open]);
        expect(heard.haptics, isEmpty);
        expect(drawn.alerts, isEmpty);
      });

      test('N-01 N-08 a banner sounds and trembles through the door, and is '
          'drawn without either', () async {
        await sink.alert(
          NoticeAlert.banner(
            notice,
            sound: const NoticeSound.standard(),
            vibrate: true,
          ),
          chat: chat,
        );
        expect(heard.sounds, [other]);
        expect(heard.haptics, [?haptic]);
        expect(drawn.alerts, [
          (
            alert: NoticeAlert.banner(
              notice,
              sound: const NoticeSound.none(),
              vibrate: false,
            ),
            chat: chat,
          ),
        ]);
      });

      test('N-03 each setting is its own', () async {
        await sink.alert(
          NoticeAlert.banner(
            notice,
            sound: const NoticeSound.standard(),
            vibrate: false,
          ),
          chat: chat,
        );
        expect(heard.sounds, [other]);
        expect(heard.haptics, isEmpty);
        heard.played.clear();
        await sink.alert(
          const NoticeAlert.inApp(
            sound: NoticeSound.none(),
            vibrate: true,
            preview: false,
          ),
          chat: chat,
        );
        expect(heard.sounds, isEmpty);
        expect(heard.haptics, [?haptic]);
        // Nothing of it is left to draw.
        expect(drawn.alerts, hasLength(1));
      });

      test(
        'N-01 a posted one is ${playsPosted ? 'the app\'s' : 'the '
                  'system\'s'} to play',
        () async {
          await sink.post(notices, alert: inApp);
          expect(heard.sounds, [if (playsPosted) noticeSlot]);
          expect(heard.haptics, isEmpty);
          expect(drawn.posts.single.alert, switch (playsPosted) {
            true => const NoticeAlert.inApp(
              sound: NoticeSound.none(),
              vibrate: true,
              preview: true,
            ),
            false => inApp,
          });
        },
      );

      test('what has no sound inside the app is passed on as it is', () async {
        for (final alert in const [
          NoticeAlert.none(),
          NoticeAlert.system(),
          quietly,
        ]) {
          await sink.post(notices, alert: alert);
          expect(drawn.posts.last.alert, alert);
        }
        await sink.alert(const NoticeAlert.system(), chat: chat);
        expect(drawn.alerts.single.alert, const NoticeAlert.system());
        expect(heard.played, isEmpty);
      });
    });
  }

  test('A-23 on Android a message in the open chat is silent while the '
      'microphone records', () async {
    recording = true;
    final sink = ChatNoticeCueSink(drawn, cues: cues(_android));
    await sink.alert(const NoticeAlert.inChat(), chat: chat);
    expect(heard.sounds, isEmpty);
  });

  test('V-48 a message of another chat, from the notification model to the '
      "sink, has the notice's sound; a banner is all that is left to draw", () {
    final date = DateTime.utc(2026);
    final model = MessageNotifications(
      sink: ChatNoticeCueSink(drawn, cues: cues(_iOS)),
      policy: NotificationPolicy.ios,
      now: () => date,
    )..foregroundChanged(foreground: true);
    addTearDown(model.dispose);
    model.heard(
      SyncCommit(
        state: SyncState(pts: 1, date: date),
        updates: [
          SyncUpdate.newMessage(
            chat,
            CachedMessage(
              id: 1,
              sender: 'Anna',
              createdAt: date,
              updatedAt: date,
              body: '',
            ),
            preview: MessagePreview.text('hi'),
          ),
        ],
        chats: [
          ChatSummary(
            chat: chat,
            title: 'Chat',
            kind: ChatKind.direct,
            unreadCount: 1,
          ),
        ],
        removedChats: const {},
      ),
    );
    expect(heard.sounds, [noticeSlot]);
    expect(
      drawn.alerts.single.alert,
      isA<NoticeAlert$Banner>()
          .having((banner) => banner.sound, 'sound', const NoticeSound.none())
          .having((banner) => banner.vibrate, 'vibrate', isFalse),
    );
  });

  test('one door is asked as it is bound now', () {
    addTearDown(ChromeCues.unbind);
    const chat = ChatCues(policy: ChatCuePolicy.android);
    ChromeCues.bind(ChromeCues(table: ChromeCueTable.android, sink: heard));
    chat.sent(isOpen: true);
    expect(heard.sounds, [sentSlot]);
  });

  NotificationSinkContract.run(() {
    final inner = FakeNotificationSink();
    return NotificationSinkHarness(
      sink: ChatNoticeCueSink(inner, cues: cues(_iOS)),
      respond: inner.respond,
    );
  });

  // --- The switches ----------------------------------------------------------

  group('S-03 the switches', () {
    // Ticks that are felt too, so that the switch of the sounds shows what it
    // leaves alone.
    const felt = ChromeCueTable({
      ChromeMoment.messageSent: ChromeCue(
        haptic: ChromeHapticKind.light,
        sound: sentSlot,
      ),
      ChromeMoment.messageReceived: ChromeCue(
        haptic: ChromeHapticKind.soft,
        sound: receivedSlot,
      ),
      ChromeMoment.noticeArrived: ChromeCue(
        haptic: trembles,
        sound: noticeSlot,
      ),
    });
    const all = [ChromeHapticKind.light, ChromeHapticKind.soft, trembles];

    Future<void> everything({
      required bool inChatSound,
      bool sounds = true,
      bool haptics = true,
      Set<ChromeMoment> ticks = ChatUiCues.ticks,
    }) async {
      heard.played.clear();
      final chatCues = cues(
        _android,
        table: felt,
        sink: ChatUiCues.gate(
          heard,
          settings: () => NotificationSettings(inChatSound: inChatSound),
          sounds: () => sounds,
          haptics: () => haptics,
          ticks: ticks,
        ),
      )..sent(isOpen: true);
      final sink = ChatNoticeCueSink(drawn, cues: chatCues);
      await sink.alert(const NoticeAlert.inChat(), chat: chat);
      await sink.alert(
        NoticeAlert.banner(
          notice,
          sound: const NoticeSound.standard(),
          vibrate: true,
        ),
        chat: chat,
      );
    }

    test('with the in-chat sound off neither tick sounds; the notice does, '
        'and all of it is felt', () async {
      await everything(inChatSound: true);
      expect(heard.sounds, [sentSlot, receivedSlot, noticeSlot]);
      expect(heard.haptics, all);
      await everything(inChatSound: false);
      expect(heard.sounds, [noticeSlot]);
      expect(heard.haptics, all);
    });

    test('"Sounds" and "Haptics" each hold all of theirs', () async {
      await everything(inChatSound: true, sounds: false);
      expect(heard.sounds, isEmpty);
      expect(heard.haptics, all);
      await everything(inChatSound: true, haptics: false);
      expect(heard.sounds, hasLength(3));
      expect(heard.haptics, isEmpty);
      await everything(inChatSound: true, sounds: false, haptics: false);
      expect(heard.played, isEmpty);
    });

    test('which moments the in-chat sound is about is the host\'s', () async {
      await everything(
        inChatSound: false,
        ticks: const {ChromeMoment.noticeArrived},
      );
      expect(heard.sounds, [sentSlot, receivedSlot]);
    });
  });

  // --- A host's own ----------------------------------------------------------

  group('a host', () {
    const bell = ChromeSoundSlot('bell');
    const whoosh = ChromeMoment('whoosh');

    test('gives any platform another sound or haptic for each moment, or '
        'none', () async {
      for (final system in _systems) {
        for (final (cue, sounds, haptics) in const [
          (
            ChromeCue(sound: bell, haptic: ChromeHapticKind.heavy),
            [bell, bell, bell],
            [
              ChromeHapticKind.heavy,
              ChromeHapticKind.heavy,
              ChromeHapticKind.heavy,
            ],
          ),
          (ChromeCue.none, <ChromeSoundSlot>[], <ChromeHapticKind>[]),
        ]) {
          heard.played.clear();
          final chatCues = cues(
            system,
            table: ChromeCueTable.forPlatform(system.platform, web: system.web)
                .withRows({
                  ChromeMoment.messageSent: cue,
                  ChromeMoment.messageReceived: cue,
                  ChromeMoment.noticeArrived: cue,
                }),
          )..sent(isOpen: true);
          final sink = ChatNoticeCueSink(drawn, cues: chatCues);
          await sink.alert(const NoticeAlert.inChat(), chat: chat);
          await sink.alert(
            NoticeAlert.banner(
              notice,
              sound: const NoticeSound.standard(),
              vibrate: true,
            ),
            chat: chat,
          );
          expect(heard.sounds, sounds, reason: name(system));
          expect(heard.haptics, haptics, reason: name(system));
        }
      }
    });

    test('names moments of its own, or none', () async {
      final chatCues = cues(
        _android,
        policy: ChatCuePolicy.android.copyWith(
          sent: () => whoosh,
          received: () => null,
          notice: () => null,
        ),
        table: ChromeCueTable.android.withRow(
          whoosh,
          const ChromeCue(sound: bell),
        ),
      )..sent(isOpen: true);
      final sink = ChatNoticeCueSink(drawn, cues: chatCues);
      await sink.alert(const NoticeAlert.inChat(), chat: chat);
      await sink.alert(
        NoticeAlert.banner(
          notice,
          sound: const NoticeSound.standard(),
          vibrate: true,
        ),
        chat: chat,
      );
      expect(heard.moments, [whoosh]);
      // The banner is still shown.
      expect(drawn.alerts, hasLength(1));
    });

    test('turns each rule over', () async {
      final policy = ChatCuePolicy.android.copyWith(
        ticksOutsideChat: true,
        ticksSilentSends: true,
        playsPostedNotices: true,
      );
      final chatCues = cues(_android, policy: policy)
        ..sent(isOpen: false, isSilent: true);
      await ChatNoticeCueSink(
        drawn,
        cues: chatCues,
      ).post(notices, alert: inApp);
      expect(heard.sounds, [sentSlot, noticeSlot]);
      expect(policy, isNot(ChatCuePolicy.android));
      expect(ChatCuePolicy.android.copyWith(), ChatCuePolicy.android);
      expect(
        ChatCuePolicy.android.copyWith().hashCode,
        ChatCuePolicy.android.hashCode,
      );
    });
  });

  // --- A chosen tone ----------------------------------------------------------

  group('N-14 a notice with a tone chosen', () {
    const knock = NoticeToneId('knock');
    const tones = [
      NoticeTone(id: knock, title: 'Knock', origin: NoticeToneOrigin.account),
    ];
    final file = FakeToneCatalog.fileOf(knock);

    late FakeToneCatalog catalog;
    ChatNoticeCueSink over(FakeToneCatalog tones, [_System on = _android]) {
      catalog = tones;
      addTearDown(tones.dispose);
      return ChatNoticeCueSink(
        drawn,
        cues: ChatCues(
          policy: ChatCuePolicy.forPlatform(on.platform, web: on.web),
          tones: tones,
          door: ChromeCues(
            table: ChromeCueTable.forPlatform(on.platform, web: on.web),
            sink: heard,
            isRecording: () => recording,
            now: () => now,
          ),
        ),
      );
    }

    NoticeAlert inApp(NoticeSound sound, {bool vibrate = false}) =>
        NoticeAlert.inApp(sound: sound, vibrate: vibrate, preview: false);
    List<Uri?> samples() => [
      for (final (_, cue) in heard.played)
        if (cue.sound == noticeSlot) cue.sample,
    ];

    test('plays its file, as a notice, at its volume', () async {
      await over(
        FakeToneCatalog(known: tones),
      ).alert(inApp(const NoticeSound.tone(knock, volume: 0.5)), chat: chat);
      await pumpEventQueue();
      expect(samples(), [file]);
      expect(heard.played.single.$2.volume, 0.5);
    });

    test('plays the default once while its file is on its way, and the tone '
        'the next time', () async {
      final sink = over(FakeToneCatalog(known: tones, pending: {knock}));
      await sink.alert(inApp(const NoticeSound.tone(knock)), chat: chat);
      await pumpEventQueue();
      expect(samples(), [null]);

      catalog.bring(knock);
      await sink.alert(inApp(const NoticeSound.tone(knock)), chat: chat);
      await pumpEventQueue();
      expect(samples(), [null, file]);
    });

    test('plays the default when the tone is gone, when the catalogue throws '
        'and when there is none', () async {
      await over(
        FakeToneCatalog(),
      ).alert(inApp(const NoticeSound.tone(knock)), chat: chat);
      await over(
        FakeToneCatalog(known: tones)..failure = Exception(),
      ).alert(inApp(const NoticeSound.tone(knock)), chat: chat);
      cues(_android).alert(inApp(const NoticeSound.tone(knock)));
      await pumpEventQueue();
      expect(samples(), [null, null, null]);
    });

    test('is felt at once, before its file is found, and once', () async {
      final sink = over(FakeToneCatalog(known: tones));
      catalog.gate.pause();
      await sink.alert(
        inApp(const NoticeSound.tone(knock), vibrate: true),
        chat: chat,
      );
      expect(heard.haptics, [trembles]);
      expect(samples(), isEmpty);
      catalog.gate.resume();
      await pumpEventQueue();
      expect(heard.haptics, [trembles]);
      expect(samples(), [file]);
    });

    test('of a banner is left out of what is drawn', () async {
      await over(FakeToneCatalog(known: tones), _iOS).alert(
        NoticeAlert.banner(
          notice,
          sound: const NoticeSound.tone(knock),
          vibrate: false,
        ),
        chat: chat,
      );
      await pumpEventQueue();
      expect(samples(), [file]);
      expect(drawn.alerts, hasLength(1));
    });

    test('the volume of the choice is the default sound\'s too', () {
      cues(_desktop).alert(inApp(const NoticeSound.standard(volume: 0.25)));
      expect(heard.played.single.$2.volume, 0.25);
    });
  });

  group('N-07 how a notice vibrates', () {
    const vibrates = NoticeAlert.inApp(
      sound: NoticeSound.none(),
      vibrate: true,
      preview: false,
    );

    // Its preset; what is felt of a notice that is to vibrate.
    const presets = [
      (_android, NoticeVibration.standard, 1),
      (_iOS, NoticeVibration.standard, 1),
      (_desktop, NoticeVibration.standard, 0),
      (_web, NoticeVibration.browser, 1),
    ];
    for (final (system, vibration, times) in presets) {
      test('on ${name(system)}', () {
        cues(system).alert(vibrates);
        expect(
          ChatCuePolicy.forPlatform(system.platform, web: system.web).vibration,
          vibration,
        );
        expect(heard.haptics, List.filled(times, trembles));
        expect([
          for (final (_, cue) in heard.played) cue.pattern,
        ], List.filled(times, vibration.pattern));
      });
    }

    // The user's choice; whether the ringer is silent, null for unknown;
    // whether it is felt, and its steps in milliseconds.
    const modes = [
      (NoticeVibration.standard, null, true, null),
      (NoticeVibration.short, null, true, [0, 100, 0, 100]),
      (NoticeVibration.long, null, true, [0, 1000]),
      (NoticeVibration.browser, null, true, [0, 200, 100, 200]),
      (null, null, false, null),
      (NoticeVibration.whenRingerSilent, true, true, null),
      (NoticeVibration.whenRingerSilent, false, false, null),
      (NoticeVibration.whenRingerSilent, null, false, null),
    ];
    for (final (mode, silent, isFelt, steps) in modes) {
      test('$mode with the ringer silent: $silent', () {
        ChatCues(
          policy: ChatCuePolicy.android,
          vibration: () => mode,
          isRingerSilent: silent == null ? null : () => silent,
          door: ChromeCues(table: ChromeCueTable.android, sink: heard),
        ).alert(vibrates);
        expect(heard.haptics, [if (isFelt) trembles]);
        if (!isFelt) return;
        expect(
          heard.played.single.$2.pattern?.steps,
          steps?.map((step) => Duration(milliseconds: step)),
        );
      });
    }

    test('one the settings keep still stays still', () {
      cues(_android).alert(
        const NoticeAlert.inApp(
          sound: NoticeSound.none(),
          vibrate: false,
          preview: false,
        ),
      );
      expect(heard.played, isEmpty);
    });
  });
}
