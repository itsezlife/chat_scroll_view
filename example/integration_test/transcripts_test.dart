import 'dart:convert';
import 'dart:io';

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatPlainTextBody;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/transcription_composition.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/sound_layer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:message_media/message_media.dart';

/// A voice (Ogg with Opus) and a round video (MP4) with speech, transcribed
/// by the real service: the words open under each. On Android, whose look has
/// it, the word being said is marked while the voice plays, muted; that one
/// has not run yet.
///
/// **A run with a key is two requests somebody pays for**, and sends the two samples
/// to the service: give it speech a machine made, never a person's. The key
/// comes with the app's own define; without it and the samples that test is
/// skipped, and the other sends nothing.
///
/// ```shell
/// flutter test integration_test/transcripts_test.dart -d <device-id> \
///   --dart-define-from-file=<the file with DEEPGRAM_SECRET> \
///   --dart-define=VOICE="$(base64 -i voice.ogg)" \
///   --dart-define=ROUND="$(base64 -i round.mp4)"
/// ```
///
/// **On a phone it takes the installed app's place, and the app's data with
/// it.** Run it there only when that data may go.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const voice = String.fromEnvironment('VOICE');
  const round = String.fromEnvironment('ROUND');
  const chat = ChatId('chat');
  final config = AppConfig(speechKey: AppConfig.fromEnvironment().speechKey);

  Finder inRow(int message, Type type) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) =>
          widget is MessageMediaBubbleLayout && widget.messageId == message,
    ),
    matching: find.byType(type),
  );

  Future<bool> until(WidgetTester tester, bool Function() done) async {
    final clock = Stopwatch()..start();
    while (!done() && clock.elapsed < const Duration(seconds: 40)) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    return done();
  }

  // The chat whose last messages, from 10 on, are [samples]: like a bundled
  // sound, with bytes of their own where given.
  Future<Dependencies> open(
    WidgetTester tester,
    List<({BundledSound like, String? bytes, String ending})> samples, {
    SpeechRecogniserStarter speech = TranscriptionComposition.recogniser,
  }) async {
    final folder = Directory.systemTemp.createTempSync('transcripts_');
    addTearDown(() => folder.deleteSync(recursive: true));
    await tester.pumpWidget(const SizedBox());
    final dependencies = await $initializeDependencies(
      environment: InitializationEnvironment(
        config: config,
        ownsProcess: false,
        cacheDirectory: (name) async =>
            (Directory('${folder.path}/$name')..createSync()).path,
        databaseDirectory: null,
        sound: () => SoundPorts.device(recordsSilence: true),
        speech: speech,
        keyValueStore: FakeKeyValueStore(),
      ),
    );
    addTearDown(dependencies.dispose);
    dependencies.playback.player.setMuted(muted: true);

    MediaItem itemOf(
      int id,
      ({BundledSound like, String? bytes, String ending}) sample,
    ) {
      final like = sample.like;
      var descriptor = like.descriptor;
      if (sample.bytes case final encoded?) {
        final path = '${folder.path}/$id.${sample.ending}';
        final bytes = base64Decode(encoded.replaceAll(RegExp(r'\s'), ''));
        File(path).writeAsBytesSync(bytes);
        final media = dependencies.account.outbox.media;
        final key = media.mint();
        media.know(key, OutgoingSource.file(path));
        descriptor = descriptor.copyWith(
          key: key.contentKey,
          byteSize: bytes.length,
        );
      }
      return MediaItem(
        id: MediaItemId('$id.0'),
        descriptor: descriptor,
        kind: like.kind,
        audio: like.audio,
      );
    }

    final source = GeneratedChatDataSource(messageCount: 10 + samples.length)
      ..upsertMessages([
        for (final (index, sample) in samples.indexed)
          ChatMessage.user(
            id: 10 + index,
            sender: 'Ada',
            createdAt: DateTime(2026, 12, 26, 10),
            updatedAt: DateTime(2026, 12, 26, 10),
            content: '',
            hasMedia: true,
            media: [itemOf(10 + index, sample)],
          ),
      ]);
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
              child: MessageMarkdownTheme(child: ChatWidthTheme(child: child!)),
            ),
          ),
          home: ChatScreen(
            dependencies: dependencies.chat,
            chatId: chat,
            chats: ChatRepository$Lab(
              dependencies.chat,
              source: () async => source,
            ),
            title: 'Ada',
          ),
        ),
      ),
    );
    return dependencies;
  }

  // Taps the button of [message]; what came of it.
  Future<TranscriptionState$Done> transcribe(
    WidgetTester tester,
    Dependencies dependencies,
    int message,
  ) async {
    final button = inRow(message, MediaTranscriptGlyph);
    expect(await until(tester, () => button.evaluate().isNotEmpty), isTrue);
    await tester.tap(button);
    final state = dependencies.transcription.stateOf((
      chat: chat,
      message: message,
      item: MediaItemId('$message.0'),
    ));
    await until(
      tester,
      () => switch (state.value) {
        TranscriptionState$Done() || TranscriptionState$Failed() => true,
        _ => false,
      },
    );
    final done = state.value;
    expect(done, isA<TranscriptionState$Done>(), reason: '$done');
    final words = inRow(message, ChatPlainTextBody);
    expect(await until(tester, () => words.evaluate().isNotEmpty), isTrue);
    done as TranscriptionState$Done;
    expect(tester.widget<ChatPlainTextBody>(words).text, done.text);
    return done;
  }

  testWidgets(
    'the words of a voice and of a round video open',
    (tester) async {
      final dependencies = await open(tester, [
        (like: BundledSounds.hello, bytes: voice, ending: 'ogg'),
        (like: BundledSounds.sunrise, bytes: round, ending: 'mp4'),
      ]);
      for (final message in [10, 11]) {
        final done = await transcribe(tester, dependencies, message);
        expect(done.text, isNotEmpty);
        expect(done.words, isNotEmpty);
      }
    },
    skip: config.speechKey.isEmpty || voice.isEmpty || round.isEmpty,
  );

  testWidgets('the word being said is marked while the voice plays; nothing '
      'is sent', (tester) async {
    final dependencies = await open(
      tester,
      [(like: BundledSounds.hello, bytes: null, ending: '')],
      speech: (_) => const _Heard(
        HeardSpeech(
          'one two three',
          isFinal: true,
          words: [
            TranscribedWord(start: 0, end: 3, from: Duration.zero),
            TranscribedWord(
              start: 4,
              end: 7,
              from: Duration(milliseconds: 500),
            ),
            TranscribedWord(start: 8, end: 13, from: Duration(seconds: 1)),
          ],
        ),
      ),
    );
    await transcribe(tester, dependencies, 10);
    final row = tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageMediaBubbleLayout && widget.messageId == 10,
      ),
    );
    final tint = tester
        .widget<ChatPlainTextBody>(inRow(10, ChatPlainTextBody))
        .underlay;
    expect(tint, isNotNull);
    var moved = 0;
    void count() => moved++;
    tint!.addListener(count);
    addTearDown(() => tint.removeListener(count));
    await tester.pump(const Duration(seconds: 1));
    expect(moved, 0, reason: 'nothing is said yet');

    await tester.tapAt(row.topLeft + const Offset(34, 50));
    final player = dependencies.playback.player;
    expect(
      await until(
        tester,
        () =>
            (player.foremost.value?.position ?? Duration.zero) >
            const Duration(seconds: 1),
      ),
      isTrue,
      reason: '${player.refusal.value} ${player.foremost.value?.state.value}',
    );
    expect(moved, greaterThan(0));
    player.foremost.value?.close();
    await tester.pump(const Duration(seconds: 1));
  }, skip: !Platform.isAndroid);
}

/// A recogniser that has its answer.
final class _Heard implements SpeechRecogniser {
  const _Heard(this.speech);

  final HeardSpeech speech;

  @override
  Stream<HeardSpeech> hear(SpokenRecording recording) => Stream.value(speech);

  @override
  void close() {}
}
