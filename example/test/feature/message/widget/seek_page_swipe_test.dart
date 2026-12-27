/// A finger that seeks a row against the page it is on: a drag that begins on
/// a waveform or a seek line is the row's though it goes the way that closes
/// the page, and one that begins beside it still closes the page.
///
/// **Seam:** a `MessageBubble` row of a `ChatScrollView` in an
/// `AppPageRoute`, on a device whose touch slop is a phone's.
library;

import 'dart:ui' show GestureSettings;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/message_media_taps_fake.dart';
import '../../../support/test_l10n.dart';

const Size _screen = Size(360, 780);
const String _sender = 'Alice';
const MediaItemId _item = MediaItemId('0.0');

final class _Row {
  _Row(this.tester, this.playback);

  static Future<_Row> pump(
    WidgetTester tester, {
    MessageMediaPolicy policy = const MessageMediaPolicy.android(),
    BundledSound sound = BundledSounds.hello,
  }) async {
    final scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    final emoji = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    final state = MessageMediaState();
    final media = MessageMediaBinding(
      chatId: const ChatId('chat-1'),
      resolver: FakeLinkPreviewResolver(),
      policy: policy,
      taps: MessageMediaTaps$Fake(),
    );
    final host = MessageBodyContext(
      documents: BundledDocuments.document,
      stickerFor: AnimatedEmojiPack.stickerFor,
      assets: scope,
      policy: emoji,
      media: media,
    );
    final selection = ChatSelectionController(chatId: 'chat-1');
    final controller = ChatScrollController();
    final source = GeneratedChatDataSource(messageCount: 1)
      ..upsertMessages([
        SeedMediaMessage(
          sounds: [(sound: sound, lifetime: MediaLifetime.none)],
        ).toMessage(
          id: 0,
          sender: const SeedPerson(UserId(SeedPerson.firstId), _sender),
          time: DateTime.utc(2026),
        ),
      ]);
    final navigator = GlobalKey<NavigatorState>();
    final playback = FakeMediaItemPlayback();
    [
      playback.dispose,
      source.dispose,
      controller.dispose,
      selection.dispose,
      media.dispose,
      state.dispose,
      emoji.dispose,
      scope.dispose,
    ].forEach(addTearDown);
    tester.view
      ..physicalSize = _screen * 2
      ..devicePixelRatio = 2
      ..gestureSettings = const GestureSettings(physicalTouchSlop: 16);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: TestL10n.chrome,
            child: ChatWidthTheme(child: child!),
          ),
        ),
        navigatorKey: navigator,
        home: const SizedBox.expand(),
      ),
    );
    navigator.currentState!
        .push(
          AppPageRoute<void>(
            builder: (_) => ContentAssetProvider(
              scope: scope,
              child: MessageMediaStateScope(
                state: state,
                child: MediaItemPlaybackScope(
                  playback: playback,
                  child: Scaffold(
                    body: ChatScrollView(
                      dataSource: source,
                      controller: controller,
                      selectionController: selection,
                      messageBuilder: (context, id, message, status, run) =>
                          switch (message) {
                            final message? => MessageBubble(
                              isOutgoing: false,
                              message: message,
                              runLayout: run,
                              selection: selection,
                              host: host,
                            ),
                            null => const SizedBox(height: 40),
                          },
                    ),
                  ),
                ),
              ),
            ),
          ),
        )
        .ignore();
    final row = _Row(tester, playback);
    await row.settle();
    return row;
  }

  final WidgetTester tester;
  final FakeMediaItemPlayback playback;

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Where the page is.
  double get page => tester.getTopLeft(find.byType(Scaffold)).dx;

  /// The item's row.
  Rect get item => tester.getRect(find.byKey(const ValueKey(_item)));

  /// The middle of a voice's waveform, and of a track's seek line.
  Offset get wave => item.topCenter + const Offset(0, 22);
  Offset get line => item.topCenter + const Offset(0, 44);

  List<String> get heard => [
    for (final intent in playback.intents) intent.name,
  ];

  void put(MediaPlaybackPhase phase) => playback.put(
    _item,
    MediaPlaybackState$Active(
      phase,
      position: const Duration(seconds: 1),
      duration: const Duration(seconds: 8),
    ),
  );

  /// Drags from [at] by [by], in the small steps a finger makes.
  Future<TestGesture> drag(Offset at, double by) async {
    final finger = await tester.startGesture(at);
    for (var moved = 0.0; moved < by.abs(); moved += 3) {
      await finger.moveBy(Offset(3 * by.sign, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    return finger;
  }
}

void main() {
  const android = MessageMediaPolicy.android();
  const ios = MessageMediaPolicy.ios();
  const playing = MediaPlaybackPhase.playing;

  for (final (name, policy, phase) in [
    ('android, not started', android, null),
    ('android, playing', android, playing),
    ('android, paused', android, MediaPlaybackPhase.paused),
    ('ios, playing', ios, playing),
  ]) {
    for (final by in [90.0, -60.0]) {
      testWidgets('$name: a drag from the waveform by $by seeks, and the page '
          'stays', (tester) async {
        final row = await _Row.pump(tester, policy: policy);
        if (phase != null) row.put(phase);
        await row.settle();
        final finger = await row.drag(row.wave, by);
        expect(row.page, 0);
        expect(row.heard, contains('beginScrub'));
        await finger.up();
        await row.settle();
        expect(row.page, 0);
        expect(row.heard, containsAllInOrder(['seek', 'endScrub']));
      });
    }
  }

  testWidgets('a drag from beside it closes the page', (tester) async {
    final row = await _Row.pump(tester);
    final finger = await row.drag(
      row.item.bottomLeft + const Offset(60, 60),
      90,
    );
    expect(row.page, greaterThan(40));
    expect(row.heard, isEmpty);
    await finger.up();
    await row.settle();
  });

  testWidgets('a waveform that seeks nothing leaves the drag to the page', (
    tester,
  ) async {
    final row = await _Row.pump(tester, policy: ios);
    final finger = await row.drag(row.wave, 90);
    expect(row.page, greaterThan(40));
    expect(row.heard, isEmpty);
    await finger.up();
    await row.settle();
  });

  testWidgets('a track\'s seek line is the same', (tester) async {
    final row = await _Row.pump(tester, sound: BundledSounds.morning);
    row.put(playing);
    await row.settle();
    final finger = await row.drag(row.line, 90);
    expect(row.page, 0);
    expect(row.heard, contains('beginScrub'));
    await finger.up();
    await row.settle();
  });

  testWidgets('a finger that moved less than the seek needs is still a tap', (
    tester,
  ) async {
    final row = await _Row.pump(tester);
    final finger = await row.drag(row.wave, 10);
    await finger.up();
    await row.settle();
    expect(row.page, 0);
    expect(row.heard, ['toggle']);
  });
}
