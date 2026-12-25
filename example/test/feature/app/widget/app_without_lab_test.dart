/// The app of a build without the lab: every seam at its own default, and a
/// chat, the panel and a clip work with no lab object made. And no file of
/// the app but the initialization names the lab.
library;

import 'dart:io';

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/app_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/video_sticker_pack.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_video_decoder/mpx_video_decoder.dart';
import 'package:mpx_video_decoder/testing.dart';
import 'package:panel_pages/panel_pages.dart' show EmojiPage;

import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a chat with a clip, and the panel, open without the lab', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = FakeSoftKeyboard();
    addTearDown(keyboard.dispose);

    final clip = VideoStickerPack.stickers.first;
    final engine = FakeVideoEngine()
      ..accept(
        File(clip.assetPath).readAsBytesSync(),
        const VideoInfo(
          width: 512,
          height: 512,
          duration: Duration(seconds: 2),
          frameRate: 20,
          hasAlpha: true,
        ),
        frameCount: 40,
      );
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(
        config: const AppConfig(lab: LabConfig(debugTools: false)),
        startVideo: ({required clock, required memoryPressure, textures}) =>
            VideoPlayback.startPixel(
              clock: clock,
              memoryPressure: memoryPressure,
              engineFactory: () async => engine,
            ),
      ),
    ))!;
    expect(dependencies.lab, same(AppLab.none));
    expect(dependencies.lab.tuning, same(PlaybackTuning.standard));
    expect(dependencies.lab.trace, same(MediaTrace.none));

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        // The clip's file is read on the real clock.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(
      dependencies.inject(
        ChatDemoApp(
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () async => GeneratedChatDataSource(
              messageCount: 4,
              style: GeneratedMessageStyle.showcase,
              showcase: [StickerMessageBody.of(clip)],
            ),
          ),
        ),
      ),
    );
    await settle();
    expect(find.byType(ChatScrollView), findsOneWidget);
    expect(engine.openClips, greaterThan(0), reason: 'the clip plays');

    await tester.tap(find.byKey(ChatHeader.menuKey));
    await settle();
    expect(find.byKey(ChromeMenuRow.keyOf('settings')), findsOneWidget);
    expect(find.byKey(ChromeMenuRow.keyOf('debug')), findsNothing);
    await tester.binding.handlePopRoute();
    await settle();

    await tester.tap(
      find.byKey(const ValueKey<String>(ChatComposerActions.panel)),
    );
    await settle();
    expect(find.byType(EmojiPage), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The clip plays on: its clock stops with the app, inside the test.
    await tester.pumpWidget(const SizedBox());
    dependencies.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  test('only the initialization imports the lab', () {
    const lab = 'lib/src/feature/lab/';
    const initialization = 'lib/src/feature/initialization/';
    final importers = [
      for (final File(:path, :readAsStringSync) in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (path.endsWith('.dart') &&
            !path.startsWith(lab) &&
            !path.startsWith(initialization) &&
            readAsStringSync().contains('feature/lab/'))
          path,
    ];
    expect(importers, isEmpty);
  });

  test('one place tests whether the build carries the lab', () {
    final readers = [
      for (final File(:path, :readAsStringSync) in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (path.endsWith('.dart'))
          for (final _ in 'AppConfig.labBuilt'.allMatches(readAsStringSync()))
            path,
    ];
    expect(readers, [
      'lib/src/feature/initialization/data/initialize_dependencies.dart',
    ]);
  });
}
