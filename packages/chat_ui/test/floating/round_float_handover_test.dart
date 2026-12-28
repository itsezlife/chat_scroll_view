/// V-42: one round video, its picture in the row or in the float: a real row
/// in a list on a screen, the float over the app, one fake player.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_core/testing.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

const _chat = CachedChatId('7');

final class _Rig {
  _Rig(this.tester);

  final WidgetTester tester;
  final MediaItem round = MediaItemFixtures.round();
  final FakeSharedPlayer player = FakeSharedPlayer(
    policy: SharedPlayerPolicy.$Android,
  );
  final MediaRowPictures rows = MediaRowPictures();
  final ScrollController scroll = ScrollController();
  final GlobalKey<NavigatorState> navigator = GlobalKey();
  late final FloatingMediaController float = FloatingMediaController(
    player: player,
    rows: rows,
    policy: FloatingMediaPolicy.of(SoundPlatform.android),
  );

  Future<void> pump() async {
    final scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    final state = MessageMediaState();
    final selection = ChatSelectionController(
      policy: const ChatSelectionPolicy.mobile(),
    );
    final playback = ChatItemPlayback(
      player: player,
      owner: '$_chat',
      entryOf: (id) =>
          ChatPlaybackEntry(chat: _chat, messageId: 0, item: round),
    );
    addTearDown(scope.dispose);
    addTearDown(state.dispose);
    addTearDown(selection.dispose);
    addTearDown(playback.dispose);
    addTearDown(rows.dispose);
    addTearDown(float.dispose);
    const policy = MessageMediaPolicy.android();
    final row = MediaPlayingBuilder(
      items: [round],
      builder: (context, playing) => Align(
        alignment: Alignment.centerLeft,
        child: MessageMediaView(
          layout: policy.layout(
            MediaLayoutInput(
              text: MediaLayoutText(
                style: const TextStyle(),
                scaler: TextScaler.noScaling,
                strings: ChromeStringsPresets.english.media,
              ),
              items: [round],
              availableWidth: 300,
              listHeight: 600,
              playing: playing,
            ),
          ),
          items: [round],
          policy: policy,
          selection: selection,
          messageId: 0,
          onOpenViewer: (_) {},
        ),
      ),
    );
    final chat = Scaffold(
      body: MediaItemPlaybackScope(
        playback: playback,
        child: ListView(
          controller: scroll,
          children: [
            const SizedBox(height: 100),
            row,
            const SizedBox(height: 3000),
          ],
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        builder: (context, child) => ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: ContentAssetProvider(
              scope: scope,
              child: MessageMediaStateScope(
                state: state,
                child: MediaRowPicturesScope(
                  pictures: rows,
                  child: FloatingMediaHost(
                    floats: [
                      FloatingRound(
                        controller: float,
                        style: FloatingRoundStyle.android,
                      ),
                    ],
                    child: child!,
                  ),
                ),
              ),
            ),
          ),
        ),
        home: const Scaffold(body: Text('chats')),
      ),
    );
    navigator.currentState!
        .push<void>(MaterialPageRoute(builder: (_) => chat))
        .ignore();
    await run(500);
  }

  Future<void> play() async {
    player.voice.picture.value = const PlayerState(
      textureId: 4,
      videoSize: Size(240, 240),
      firstFrameRendered: true,
    );
    player.play(
      ChatPlaybackEntry(chat: _chat, messageId: 0, item: round).toItem()!,
    );
    await run(100);
  }

  /// Runs [ms] of frames; whether the picture was somewhere in each of them.
  Future<bool> run(int ms) async {
    var always = true;
    for (var at = 0; at < ms; at += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      if (inRow + inFloat == 0) always = false;
    }
    return always;
  }

  int get inFloat => find
      .descendant(
        of: find.byType(FloatingRound),
        matching: find.byType(Texture),
      )
      .evaluate()
      .length;

  int get inRow => find.byType(Texture).evaluate().length - inFloat;
}

void main() {
  testWidgets('V-42: scrolled away the float has the picture, scrolled back '
      'the row, and none of the frames goes without', (tester) async {
    final rig = _Rig(tester);
    await rig.pump();
    await rig.play();
    expect((rig.inRow, rig.inFloat), (1, 0));
    rig.scroll.jumpTo(1500);
    await tester.pump();
    expect(await rig.run(400), isTrue);
    expect((rig.inRow, rig.inFloat), (0, 1));
    rig.scroll.jumpTo(0);
    await tester.pump();
    expect(await rig.run(400), isTrue);
    expect((rig.inRow, rig.inFloat), (1, 0));
    expect(rig.player.voice.state.value.isOn, isTrue);
  });

  testWidgets('V-42: a screen over the chat, and the chat left, give it to '
      'the float', (tester) async {
    final rig = _Rig(tester);
    await rig.pump();
    await rig.play();
    rig.navigator.currentState!
        .push<void>(MaterialPageRoute(builder: (_) => const Scaffold()))
        .ignore();
    expect(await rig.run(900), isTrue);
    expect((rig.inRow, rig.inFloat), (0, 1));
    rig.navigator.currentState!.pop();
    await rig.run(900);
    expect((rig.inRow, rig.inFloat), (1, 0));
    rig.navigator.currentState!.pop();
    expect(await rig.run(900), isTrue);
    expect((rig.inRow, rig.inFloat), (0, 1));
    expect(find.text('chats'), findsOneWidget);
    expect(rig.player.voice.state.value.isOn, isTrue);
  });
}
