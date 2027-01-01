/// A chat's screen whose sounds are fakes: what plays, and what records.
library;

import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/testing.dart' show FakeOutboxTransfers;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/device_recorder.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/sound_layer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_capture/testing.dart' show FakeVoiceRecorder;
import 'package:mpx_core/mpx_core.dart'
    show
        FrameTexturePool,
        MediaStatus,
        PlaybackClock,
        RecordKind,
        RecordRecogniser,
        RecordSkinPolicies,
        RecordSpeech,
        SoundPlatform;
import 'package:mpx_core/mpx_core.dart' show PreparedKind, PreparedMedia;
import 'package:mpx_core/testing.dart';
import 'package:mpx_cues/testing.dart';
import 'package:mpx_library/testing.dart' show FakeMediaLibrary;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart'
    show PublishFailureReason, PublishJobState, PublishStage;

import 'device_speech_fake.dart';
import 'soft_keyboard_port_fake.dart';
import 'test_account.dart';
import 'test_dependencies.dart';
import 'tone_ports_fake.dart';

Future<VideoPlayback?> _noVideo({
  required PlaybackClock clock,
  required Listenable memoryPressure,
  FrameTexturePool? textures,
}) async => null;

/// What a bundled file is once it is on the device.
typedef SoundScreenFiles = ({
  ContentDescriptor Function(BundledSound sound) sound,
  ContentDescriptor Function(BundledPhoto photo) photo,
});

/// A [ChatScreen] of sixty messages, the last two voices of Ada's (58 and 59),
/// over the composed dependencies with a fake player and recorder.
final class SoundScreenRig {
  SoundScreenRig._(
    this.tester,
    this.dependencies,
    this.engines,
    this._transfers,
    this.keyboard,
    this._session,
    this._source,
    this._kind,
    this._direction, {
    required ChatId chatId,
    required this.ear,
    required this.volumeKeys,
    required this.samples,
    required RecordSpeech? Function() recordSpeech,
  }) : _chatId = chatId,
       _recordSpeech = recordSpeech;

  /// The chat.
  static const ChatId chat = ChatId('chat');

  /// Pumps the screen. Without [canPlay] no engine plays anything; without
  /// [records] the device has no recorder. With [playsOnce] the last voice is
  /// one that is played once, with [endsInRound] a round video. The voices'
  /// words are what [speech] hears. A [voice] is recorded by the real session
  /// over it instead of the fake one. With [live] the device writes down what
  /// is said. [chatId] is another chat of the account's, with its rights.
  /// With [endsInPicture] the last message is a photo of that lifetime.
  /// The viewers play videos on [videos].
  /// With [ending] the last messages are what it makes of the device's files
  /// and the user's id.
  /// What the device keeps is in [storage].
  /// Clips play in their rows with [startVideo], and stay their covers without.
  /// With [onServer] the voices are not on the device: the server has them,
  /// and it refuses what [refusals] names.
  static Future<SoundScreenRig> pump(
    WidgetTester tester, {
    bool canPlay = true,
    bool records = true,
    bool playsOnce = false,
    bool onServer = false,
    Map<ChatServerRequest, String> refusals = const {},
    bool endsInRound = false,
    MediaLifetime? endsInPicture,
    FakeVoiceRecorder? voice,
    SoundPlatform platform = SoundPlatform.android,
    FakeClipRecogniser? speech,
    RecordRecogniser? live,
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
    Duration? peerReadDelay,
    FakePlayerBackend? videos,
    VideoPlaybackStarter? startVideo,
    List<ChatMessage> Function(SoundScreenFiles files, UserId self)? ending,
    TextDirection? direction,
    ChatId chatId = chat,
    KeyValueStore? storage,
  }) async {
    final engines = FakePlayerBackend();
    final toneFiles = FakeToneFiles();
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    final ear = FakeRaiseDetector();
    final volumeKeys = FakePlaybackVolumeKeys();
    final samples = FakeSampleHands();
    FakeRecordSession? session;
    RecordSpeech? recordSpeech;
    final pool = switch (videos) {
      final videos? => PlayerPool(backend: videos, arbiter: FakeSoundArbiter()),
      null => null,
    };
    final transfers = FakeOutboxTransfers();
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(
        accountSync: true,
        storage: storage,
        serverRefusals: refusals,
        startVideo: startVideo ?? _noVideo,
        peerReadDelay: peerReadDelay,
        deviceSpeech: DeviceSpeech$Fake(
          recogniser: speech,
          live: live,
          models: FakeSpeechModels(),
        ),
        outboxTransfers: transfers,
        mediaLibrary: () => FakeMediaLibrary(assets: 1),
        videoPlayers: pool == null ? null : () => pool,
        sound: () => SoundPorts(
          platform: platform,
          hands: FakeSoundHands(),
          samples: samples,
          openEar: () => ear,
          volumeKeys: volumeKeys,
          hapticsOf: (_) => FakeHapticPlayer(),
          enginesOf: ({required library, required arbiter}) => PlayerBackends(
            table: PlayerEngineTable.$Android,
            backends: {if (canPlay) PlayerEngineKind.system: engines},
          ),
          toneFiles: () => toneFiles,
          recordKinds: records ? RecordKind.values.toSet() : const {},
          recordingSize: (path) async => 1000,
          recorderOf:
              ({
                required arbiter,
                required desk,
                required takes,
                required camera,
                required previewPlayer,
                required lifecycle,
                required createPath,
                required startSound,
                required speech,
              }) {
                recordSpeech = speech;
                if (voice != null) {
                  return CaptureRecordSession(
                    voice: voice,
                    speech: speech,
                    store: takes,
                    rules: desk.rules,
                    sender: desk,
                    policy: DeviceRecorder.policyOf(platform),
                    createPath: createPath,
                    lifecycle: lifecycle,
                    startSound: startSound,
                  );
                }
                return session = FakeRecordSession(
                  store: takes,
                  rules: desk.rules,
                  sender: desk,
                  recordsOn: const {RecordKind.voice},
                  skin: RecordSkinPolicies.of(platform),
                  speech: speech,
                  speechPolicy: DeviceRecorder.policyOf(platform).speech,
                );
              },
        ),
      ),
    ))!;
    // The recorder ends in the test's own time: without frames after it the
    // rest would never be disposed, and would hear the next tests' lifecycle.
    addTearDown(() async {
      dependencies.dispose();
      pool?.dispose();
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(pumpEventQueue);
        await tester.pump(const Duration(seconds: 1));
      }
    });
    // A file that is on the device, where a voice that needs its whole file
    // plays from.
    ContentDescriptor onDevice(BundledSound sound) {
      if (onServer) return sound.descriptor;
      final media = dependencies.account.outbox.media;
      final key = media.mint();
      media.know(key, OutgoingSource.file(sound.assetPath));
      return sound.descriptor.copyWith(key: key.contentKey);
    }

    ContentDescriptor pictureOnDevice(BundledPhoto photo) {
      final media = dependencies.account.outbox.media;
      final key = media.mint();
      media.know(key, OutgoingSource.file(photo.assetPath));
      return photo.descriptor.copyWith(key: key.contentKey);
    }

    final source = GeneratedChatDataSource(messageCount: 60);
    source.upsertMessages([
      for (final (index, sound) in [
        BundledSounds.hello,
        if (endsInRound) BundledSounds.sunrise else BundledSounds.answer,
      ].indexed)
        ChatMessage.user(
          id: 58 + index,
          sender: 'Ada',
          createdAt: DateTime(2026, 12, 26, 10),
          updatedAt: DateTime(2026, 12, 26, 10),
          content: '',
          hasMedia: true,
          media: [
            MediaItem(
              id: MediaItemId('${58 + index}.0'),
              descriptor: onDevice(sound),
              kind: sound.kind,
              audio: sound.audio,
              lifetime: playsOnce && index == 1
                  ? MediaLifetime.once
                  : MediaLifetime.none,
            ),
          ],
        ),
      if (endsInPicture != null)
        ChatMessage.user(
          id: 59,
          sender: 'Ada',
          createdAt: DateTime(2026, 12, 26, 10),
          updatedAt: DateTime(2026, 12, 26, 10),
          content: 'By the lake',
          hasMedia: true,
          media: [
            MediaItem(
              id: const MediaItemId('59.0'),
              descriptor: pictureOnDevice(BundledPhotos.harbour),
              kind: MediaItemKind.photo,
              lifetime: endsInPicture,
            ),
          ],
        ),
      ...?ending?.call((
        sound: onDevice,
        photo: pictureOnDevice,
      ), TestAccount.me.id),
    ]);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    final rig = SoundScreenRig._(
      tester,
      dependencies,
      engines,
      transfers,
      keyboard,
      () => session!,
      source,
      kind,
      direction,
      chatId: chatId,
      ear: ear,
      volumeKeys: volumeKeys,
      samples: samples,
      recordSpeech: () => recordSpeech,
    );
    await rig.open();
    return rig;
  }

  /// Opens the chat; again after [leave], over the messages it had.
  Future<void> open() async {
    await tester.pumpWidget(
      dependencies.inject(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AppChrome(
            dependencies: dependencies.chrome,
            child: SoundLayer(
              playback: dependencies.playback,
              navigator: () => null,
              openChat: (_) {},
              child: MessageMarkdownTheme(
                child: ChatWidthTheme(
                  child: Directionality(
                    textDirection: _direction ?? Directionality.of(context),
                    child: child!,
                  ),
                ),
              ),
            ),
          ),
          home: ChatScreen(
            dependencies: dependencies.chat,
            chatId: _chatId,
            kind: _kind,
            chats: ChatRepository$Lab(
              dependencies.chat,
              source: () async => _source,
            ),
            softKeyboard: keyboard,
            title: 'Ada',
          ),
        ),
      ),
    );
    await settle();
  }

  final WidgetTester tester;
  final Dependencies dependencies;

  /// The players made.
  final FakePlayerBackend engines;

  final FakeOutboxTransfers _transfers;

  /// The phone, which the test raises.
  final FakeRaiseDetector ear;

  /// The volume keys.
  final FakePlaybackVolumeKeys volumeKeys;

  /// What the short sounds play on.
  final FakeSampleHands samples;

  /// The on-screen keyboard's height, which the test moves.
  final SoftKeyboardPort$Fake keyboard;

  final FakeRecordSession Function() _session;
  final RecordSpeech? Function() _recordSpeech;
  final ChatDataSource _source;
  final ChatDeliveryKind _kind;
  final TextDirection? _direction;
  final ChatId _chatId;

  /// The account's server.
  ChatServer$Fake get server =>
      (dependencies.account.backend as AccountBackend$Fake).server;

  /// [happen] on the server; the device hears of it.
  Future<void> elsewhere(void Function(ChatServer$Fake server) happen) async {
    happen(server);
    // The account's cache writes in real time.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(pumpEventQueue);
      await settle(1);
    }
    await settle();
  }

  /// [time] passes on the server's clock, as the device reckons it.
  Future<void> passes(Duration time) async {
    final clock = dependencies.account.outbox.clock;
    clock.observeServerTime(clock.now().add(time));
    await settle();
  }

  /// What was sent last reaches the server.
  Future<void> publish() async {
    _transfers.setState(
      _transfers.jobs.last.id,
      const PublishJobState.publishing(),
    );
    await tester.runAsync(pumpEventQueue);
    await settle();
  }

  /// Records and sends a voice, one played once with [playsOnce].
  Future<void> sendVoice({bool playsOnce = false}) async {
    final press = await tester.startGesture(
      tester.getCenter(
        find.byKey(const ValueKey<String>(ChatComposerActions.primary)).last,
      ),
    );
    await settle(8);
    session
      ..record(const Duration(seconds: 3))
      ..lock()
      ..setViewOnce(viewOnce: playsOnce);
    await press.up();
    session.send();
    await settle(30);
    await publish();
  }

  /// Sends a photo picked to be viewed once, or as [timer] says; a video with
  /// [isVideo].
  Future<void> sendPhotoOnce({
    AttachTimer timer = const AttachTimer.once(),
    bool isVideo = false,
  }) async {
    final item = isVideo
        ? AttachItems.video('once', timer: timer)
        : AttachItems.photo('once', timer: timer);
    await tester.runAsync(() async {
      final path = File('assets/media_photos/harbour.jpg').absolute.path;
      dependencies.account.outbox
          .chat(_chatId)
          .sendPlanned(
            [PlannedSend.single(item, form: SendForm.media)],
            bodies: ['From the pier'],
            prepared: {
              item.id: PreparedMedia(
                kind: isVideo ? PreparedKind.video : PreparedKind.photo,
                path: path,
                isOriginal: false,
                byteSize: File(path).lengthSync(),
              ),
            },
          );
      await pumpEventQueue();
    });
    await settle(30);
    await publish();
  }

  /// The recorder, made with the screen.
  FakeRecordSession get session => _session();

  /// What the recorder was given for words.
  RecordSpeech get recordSpeech => _recordSpeech()!;

  /// Pumps [frames] of 50 ms.
  Future<void> settle([int frames = 20]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Lets files come from the server, in real time.
  Future<void> transfers() async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(pumpEventQueue);
      await settle(2);
    }
  }

  /// Leaves the screen and lets what still waits run out.
  Future<void> leave() async {
    await tester.pumpWidget(const SizedBox());
    await settle(100);
  }

  /// The media bubble of [message].
  Finder row(int message) => find.byWidgetPredicate(
    (widget) =>
        widget is MessageMediaBubbleLayout && widget.messageId == message,
  );

  /// Presses the control of the voice of [message].
  Future<void> press(int message) async {
    final rect = tester.getRect(row(message));
    await tester.tapAt(rect.topLeft + Offset(34, rect.height / 2 - 4));
    await settle();
  }

  /// What the control of the voice of [message] shows.
  MediaStatus control(int message) => tester
      .widget<MediaVoiceStatusGlyph>(
        find.descendant(
          of: row(message),
          matching: find.byType(MediaVoiceStatusGlyph),
        ),
      )
      .status;

  /// What was sent last could not be uploaded.
  Future<void> failLast() async {
    _transfers.setState(
      _transfers.jobs.last.id,
      const PublishJobState.failed(
        stage: PublishStage.upload,
        reason: PublishFailureReason.publisherError,
        retryable: true,
      ),
    );
    await settle();
  }

  /// A voice as a message of someone else carries it, its file on the device.
  OutgoingMediaItem voiceOfPeer() {
    const sound = BundledSounds.hello;
    return OutgoingMediaItem(
      mediaKey: dependencies.account.outbox.media.mint(),
      kind: sound.kind,
      duration: sound.descriptor.duration,
      mimeType: sound.descriptor.mimeType,
      source: OutgoingSource.file(sound.assetPath),
      audio: sound.audio,
    );
  }

  /// The user's own media bubbles, the oldest first.
  List<MessageMediaBubbleLayout> get own => [
    for (final bubble in tester.widgetList<MessageMediaBubbleLayout>(
      find.byType(MessageMediaBubbleLayout),
    ))
      if (bubble.isOutgoing) bubble,
  ]..sort((a, b) => a.messageId!.compareTo(b.messageId!));
}
