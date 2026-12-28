/// A round video's row in a group on a phone: it stands on the wallpaper with
/// no bubble around it, and while it plays all of it is on the page.
///
/// **Seam:** a `MessageBubble` row of a mounted `ChatScrollView` 360 wide
/// whose items a `FakeMediaItemPlayback` plays.
library;

import 'dart:ui' as ui;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_row_frame.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/message_media_taps_fake.dart';
import '../../../support/test_l10n.dart';

const Size _screen = Size(360, 780);
const String _sender = 'Alice';
const MediaItemId _round = MediaItemId('0.0');
const Color _page = Color(0xFF102030);

final Finder _circle = find.byKey(const ValueKey(_round));
final Finder _media = find.byType(MessageMediaBubbleLayout);

final class _Row {
  _Row(this.tester, this.playback);

  static Future<_Row> pump(
    WidgetTester tester, {
    required bool own,
    MessageMediaPolicy policy = const MessageMediaPolicy.android(),
    BundledSound sound = BundledSounds.sunrise,
    TextDirection direction = TextDirection.ltr,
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
      ..devicePixelRatio = 2;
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
        home: Directionality(
          textDirection: direction,
          child: ContentAssetProvider(
            scope: scope,
            child: MessageMediaStateScope(
              state: state,
              child: MediaItemPlaybackScope(
                playback: playback,
                child: Scaffold(
                  backgroundColor: _page,
                  body: ChatScrollView(
                    dataSource: source,
                    controller: controller,
                    selectionController: selection,
                    messageBuilder: (context, id, message, status, run) =>
                        switch (message) {
                          final message? => MessageBubble(
                            isOutgoing: own,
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
      ),
    );
    final row = _Row(tester, playback);
    await row.settle();
    return row;
  }

  final WidgetTester tester;
  final FakeMediaItemPlayback playback;

  Rect get circle => tester.getRect(_circle);

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  void play() => playback.put(
    _round,
    const MediaPlaybackState$Active(
      MediaPlaybackPhase.playing,
      position: Duration(seconds: 2),
      duration: Duration(seconds: 8),
    ),
  );

  /// What is painted at [points].
  Future<List<Color>> colorsAt(
    List<Offset> points,
  ) async => (await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & (_screen * 2));
    final bytes = (await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    ))!;
    Color at(Offset point) {
      final i =
          4 * ((point.dy * 2).round() * image.width + (point.dx * 2).round());
      return Color.fromARGB(
        bytes.getUint8(i + 3),
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    }

    return [for (final point in points) at(point)];
  }))!;
}

void main() {
  for (final own in [false, true]) {
    final side = own ? 'own' : 'another\'s';

    testWidgets('$side: no bubble is behind it and no name over it', (
      tester,
    ) async {
      final row = await _Row.pump(tester, own: own);
      final rect = tester.getRect(_media);
      final colors = await row.colorsAt([
        rect.topLeft + const Offset(6, 6),
        rect.topRight + const Offset(-6, 6),
        rect.topCenter + const Offset(0, .5),
        rect.bottomLeft + const Offset(1, -6),
      ]);
      expect(colors, everyElement(_page));
      expect(find.text(_sender), findsNothing);
    });

    testWidgets('$side: all of it is on the page while it plays, and each of '
        'its sides takes a press', (tester) async {
      final row = await _Row.pump(tester, own: own);
      final rest = row.circle;
      final avatar = find.byType(MessageAvatar);
      final avatarLeft = own ? null : tester.getRect(avatar).left;

      row.play();
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 25));
        final now = row.circle;
        expect(now.left, greaterThanOrEqualTo(0));
        expect(now.right, lessThanOrEqualTo(_screen.width));
      }
      await row.settle();
      final grown = row.circle;
      expect(grown.width, _screen.width - 28);
      expect(grown.left, greaterThanOrEqualTo(8));
      expect(grown.right, lessThanOrEqualTo(_screen.width - 8));
      for (final point in [
        grown.centerLeft + const Offset(4, 0),
        grown.centerRight - const Offset(4, 0),
      ]) {
        expect(
          tester.hitTestOnBinding(point).path.map((entry) => entry.target),
          contains(tester.renderObject(_circle)),
        );
      }
      // The avatar stays in its gutter, over the circle.
      if (avatarLeft != null) {
        final now = tester.getRect(avatar);
        expect(now.left, avatarLeft);
        expect(now.bottom, tester.getRect(_media).bottom);
        expect(
          tester.hitTestOnBinding(now.center).path.map((entry) => entry.target),
          contains(tester.renderObject(avatar)),
        );
      }

      row.playback.put(_round, const MediaPlaybackState$Idle());
      await row.settle();
      expect(row.circle, rest);
    });
  }

  testWidgets('from right to left it grows over the avatar\'s gutter at the '
      'right, its duration behind the left side', (tester) async {
    final row = await _Row.pump(
      tester,
      own: false,
      direction: TextDirection.rtl,
    );
    final rest = row.circle;
    row.play();
    await row.settle();
    final now = row.circle;
    expect(now.left, greaterThanOrEqualTo(8));
    expect(now.right, lessThanOrEqualTo(_screen.width - 8));
    final clock = tester.getRect(find.byType(MediaRoundClock));
    expect(
      clock.left - now.left,
      closeTo(
        const MediaRoundClockLook().left + .7 * (now.width - rest.width) - 40,
        .01,
      ),
    );
  });

  testWidgets('a policy with a plate shows the name beside another\'s, not '
      'beside one\'s own', (tester) async {
    final policy = MessageMediaPolicy.web();
    await _Row.pump(tester, own: false, policy: policy);
    final name = tester.getRect(find.text(_sender));
    final circle = tester.getRect(_circle);
    expect(name.left, greaterThan(circle.right));
    expect(name.top, lessThan(circle.top + 12));
    expect(name.right, lessThanOrEqualTo(_screen.width));

    await _Row.pump(tester, own: true, policy: policy);
    expect(find.text(_sender), findsNothing);
  });

  testWidgets('a policy that does not grow over the gutter keeps the circle\'s '
      'side, and the page has all of it', (tester) async {
    const android = MessageMediaPolicy.android();
    final row = await _Row.pump(
      tester,
      own: false,
      policy: android.copyWith(
        rows: android.rows.copyWith(
          round: android.rows.round.copyWith(
            growth: const MediaRoundGrowth(maxSize: 280, takesGutter: false),
          ),
        ),
      ),
    );
    final rest = row.circle;
    row.play();
    await row.settle();
    expect(row.circle.left, rest.left);
    expect(row.circle.width, 280);
    expect(row.circle.right, lessThanOrEqualTo(_screen.width));
  });
}
