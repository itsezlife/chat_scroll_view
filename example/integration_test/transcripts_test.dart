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
import 'package:chat_scroll_view_example/src/feature/audio/widget/sound_layer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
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
/// by the real service: the words open under each, and while the voice plays
/// the one being said is marked. The player is muted.
///
/// **Each run is two requests somebody pays for**, and sends the two samples
/// to the service: give it speech a machine made, never a person's. The key
/// comes with the app's own define; without it the test is skipped.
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
  final config = AppConfig(speechKey: AppConfig.fromEnvironment().speechKey);

  testWidgets(
    'the words of a voice and a round video open; the one being said is '
    'marked',
    (tester) async {
      final folder = Directory.systemTemp.createTempSync('transcripts_');
      addTearDown(() => folder.deleteSync(recursive: true));
      final dependencies = await $initializeDependencies(
        environment: InitializationEnvironment(
          config: config,
          ownsProcess: false,
          cacheDirectory: (name) async =>
              (Directory('${folder.path}/$name')..createSync()).path,
          databaseDirectory: null,
          sound: () => SoundPorts.device(recordsSilence: true),
          keyValueStore: FakeKeyValueStore(),
        ),
      );
      addTearDown(dependencies.dispose);
      dependencies.playback.player.setMuted(muted: true);

      MediaItem said(int id, BundledSound like, String sample, String ending) {
        final path = '${folder.path}/$id.$ending';
        final bytes = base64Decode(sample.replaceAll(RegExp(r'\s'), ''));
        File(path).writeAsBytesSync(bytes);
        final media = dependencies.account.outbox.media;
        final key = media.mint();
        media.know(key, OutgoingSource.file(path));
        return MediaItem(
          id: MediaItemId('$id.0'),
          descriptor: like.descriptor.copyWith(
            key: key.contentKey,
            byteSize: bytes.length,
          ),
          kind: like.kind,
          audio: like.audio,
        );
      }

      final items = [
        said(10, BundledSounds.hello, voice, 'ogg'),
        said(11, BundledSounds.sunrise, round, 'mp4'),
      ];
      final source = GeneratedChatDataSource(messageCount: 12)
        ..upsertMessages([
          for (final (index, item) in items.indexed)
            ChatMessage.user(
              id: 10 + index,
              sender: 'Ada',
              createdAt: DateTime(2026, 12, 26, 10),
              updatedAt: DateTime(2026, 12, 26, 10),
              content: '',
              hasMedia: true,
              media: [item],
            ),
        ]);
      const chat = ChatId('chat');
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
                  child: ChatWidthTheme(child: child!),
                ),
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

      Future<bool> until(bool Function() done) async {
        final clock = Stopwatch()..start();
        while (!done() && clock.elapsed < const Duration(seconds: 40)) {
          await tester.pump(const Duration(milliseconds: 50));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        return done();
      }

      Finder inRow(int message, Type type) => find.descendant(
        of: find.byWidgetPredicate(
          (widget) =>
              widget is MessageMediaBubbleLayout && widget.messageId == message,
        ),
        matching: find.byType(type),
      );
      TranscriptionState stateOf(int message) =>
          dependencies.transcription.stateOf((
            chat: chat,
            message: message,
            item: MediaItemId('$message.0'),
          )).value;

      for (final message in [10, 11]) {
        final button = inRow(message, MediaTranscriptGlyph);
        expect(await until(() => button.evaluate().isNotEmpty), isTrue);
        await tester.tap(button);
        await until(
          () => switch (stateOf(message)) {
            TranscriptionState$Done() || TranscriptionState$Failed() => true,
            _ => false,
          },
        );
        final done = stateOf(message);
        expect(done, isA<TranscriptionState$Done>(), reason: '$done');
        expect((done as TranscriptionState$Done).text, isNotEmpty);
        expect(done.words, isNotEmpty);
        final words = inRow(message, ChatPlainTextBody);
        expect(await until(() => words.evaluate().isNotEmpty), isTrue);
        expect(tester.widget<ChatPlainTextBody>(words).text, done.text);
      }

      final row = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is MessageMediaBubbleLayout && widget.messageId == 10,
        ),
      );
      await tester.tapAt(row.topLeft + const Offset(34, 30));
      final player = dependencies.playback.player;
      expect(
        await until(
          () =>
              (player.foremost.value?.position ?? Duration.zero) >
              const Duration(seconds: 1),
        ),
        isTrue,
        reason: '${player.refusal.value}',
      );
      final body = tester.widget<ChatPlainTextBody>(
        inRow(10, ChatPlainTextBody),
      );
      expect(body.underlay, isNotNull, reason: 'the word being said');
      player.foremost.value?.close();
      await tester.pump(const Duration(seconds: 1));
    },
    skip: config.speechKey.isEmpty || voice.isEmpty || round.isEmpty,
  );
}
