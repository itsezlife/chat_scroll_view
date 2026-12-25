/// A failed message's error badge per platform: on Android a small red
/// square with "!" takes the status glyph's place beside the time; on iOS
/// a red circle sits outside the bubble, past its trailing edge and level
/// with its bottom, and the time shows no status; on the desktop a red
/// circle sits beside the time.
///
/// **Seam:** `FailedBadgeStyle` (the presets and the per-platform
/// choice) and a failed `MessageBubble` bound to a `AppOutbox` (fake
/// transfers, a rejecting fake server), observed through the widget tree.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/failed_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _shot = ValueKey('failed bubble');

/// Loads the SDK's sans font under a family of this test's own, so no other
/// test's text changes; null when the SDK's font is not found.
Future<String?> _loadSdkSans(WidgetTester tester) async {
  const family = 'FailedBadgeSans';
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return null;
  final file = File(
    '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
  );
  if (!file.existsSync()) return null;
  final bytes = file.readAsBytesSync();
  await tester.runAsync(
    () => (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load(),
  );
  return family;
}

/// The pumped bubble drawn at 4 pixels a point, read for where ink is.
final class _InkRows {
  _InkRows._(this._pixels, this._width, this._origin);

  static const double _ratio = 4;

  static Future<_InkRows> of(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_shot),
    );
    final pixels = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: _ratio);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    return _InkRows._(
      pixels!,
      (boundary.size.width * _ratio).round(),
      boundary.localToGlobal(Offset.zero),
    );
  }

  final Uint8List _pixels;
  final int _width;
  final Offset _origin;

  /// The top and bottom, in global points, of the rows in [rect] holding a
  /// pixel that [ink] accepts.
  (double, double) span(Rect rect, bool Function(int r, int g, int b) ink) {
    final local = rect.shift(-_origin);
    double? top;
    double? bottom;
    for (
      var y = (local.top * _ratio).floor();
      y < (local.bottom * _ratio).ceil();
      y++
    ) {
      for (
        var x = (local.left * _ratio).floor();
        x < (local.right * _ratio).ceil();
        x++
      ) {
        final i = (y * _width + x) * 4;
        if (ink(_pixels[i], _pixels[i + 1], _pixels[i + 2])) {
          top ??= y / _ratio;
          bottom = (y + 1) / _ratio;
          break;
        }
      }
    }
    return (top! + _origin.dy, bottom! + _origin.dy);
  }
}

void main() {
  const chat = ChatId('c1');

  group('the presets', () {
    final lightFill = MessageTokens.light.failed.fill;
    final darkFill = MessageTokens.dark.failed.fill;

    test('Android: a 14 px square with 1 px corners in the time, red', () {
      const style = FailedBadgeStyle.android();
      expect(style.placement, FailedBadgePlacement.time);
      expect(style.size, 14);
      expect(style.cornerRadius, 1);
      expect(lightFill.of(style.family), const Color(0xFFDB3535));
      expect(darkFill.of(style.family), const Color(0xFFDB3535));
      expect(style.hitSize, 24);
      expect(style.opensMenu, isTrue);
    });

    test('iOS: a 22 px circle beside the bubble, 2 px off it, red by '
        'theme', () {
      const style = FailedBadgeStyle.ios();
      expect(style.placement, FailedBadgePlacement.besideBubble);
      expect(style.size, 22);
      expect(style.cornerRadius, 11);
      expect(style.gap, 2);
      expect(lightFill.of(style.family), const Color(0xFFFF3B30));
      expect(darkFill.of(style.family), const Color(0xFFEB5545));
      expect(style.hitSize, 22);
      expect(style.opensMenu, isTrue);
    });

    test('desktop: a 16 px circle in the time, which a click does not '
        'open', () {
      const style = FailedBadgeStyle.desktop();
      expect(style.placement, FailedBadgePlacement.time);
      expect(style.size, 16);
      expect(style.cornerRadius, 8);
      expect(lightFill.of(style.family), const Color(0xFFE53935));
      expect(darkFill.of(style.family), const Color(0xFFE53935));
      expect(style.hitSize, 24);
      expect(style.opensMenu, isFalse);
    });
  });

  group('the choice', () {
    Future<FailedBadgeStyle> styleAt(
      WidgetTester tester,
      AppPlatformPolicy platform, {
      Size size = const Size(400, 800),
    }) async {
      late FailedBadgeStyle style;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size),
          child: Builder(
            builder: (context) {
              style = FailedBadgeStyle.of(context, platform: platform);
              return const SizedBox();
            },
          ),
        ),
      );
      return style;
    }

    testWidgets('follows the platform family', (tester) async {
      expect(
        await styleAt(tester, const AppPlatformPolicy.android()),
        const FailedBadgeStyle.android(),
      );
      expect(
        await styleAt(tester, const AppPlatformPolicy.iOS()),
        const FailedBadgeStyle.ios(),
      );
      expect(
        await styleAt(tester, const AppPlatformPolicy.desktop()),
        const FailedBadgeStyle.desktop(),
      );
    });

    testWidgets('a wide browser window is the desktop', (tester) async {
      expect(
        await styleAt(
          tester,
          const AppPlatformPolicy.web(),
          size: const Size(1200, 800),
        ),
        const FailedBadgeStyle.desktop(),
      );
    });
  });

  group('a failed text message', () {
    Future<void> pumpFailed(
      WidgetTester tester, {
      TextDirection direction = TextDirection.ltr,
      double textScale = 1,
      String? fontFamily,
    }) async {
      final server = ChatServer$Fake(
        seed: TestAccount.seed,
        peerDelay: Duration.zero,
      );
      final demo = TestOutbox.over(
        FakeOutboxTransfers(),
        server: server,
        latency: AccountMessages$Fake.defaultLatency,
      );
      addTearDown(demo.dispose);
      final source = GeneratedChatDataSource(messageCount: 0);
      final bound = demo.chat(chat);
      await bound.bind(source).restore();
      server.script(chat, ChatServerScript.reject);
      final message = bound.sendText('failed')!;
      // The server answers on a timer.
      await tester.pump(const Duration(milliseconds: 50));
      expect(bound.binding.isFailedAt(message.position), isTrue);
      final selection = ChatSelectionController();
      addTearDown(selection.dispose);
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: ThemeData(fontFamily: fontFamily),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: Scaffold(
              body: Directionality(
                textDirection: direction,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: RepaintBoundary(
                    key: _shot,
                    child: MessageBubble(
                      isOutgoing: true,
                      message: source.getMessage(message.position)!,
                      selection: selection,
                      delivery: MessageDelivery$Outbox(bound),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Rect bubbleRect(WidgetTester tester) =>
        tester.getRect(find.byType(ChatMessageChangeTransition));

    Rect drawn(WidgetTester tester) => tester.getRect(
      find.descendant(
        of: find.byType(FailedBadge),
        matching: find.byType(DecoratedBox),
      ),
    );

    BoxDecoration decorationOf(WidgetTester tester) =>
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: find.byType(FailedBadge),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;

    testWidgets(
      'on Android sits in the bubble, after the time',
      (tester) async {
        await pumpFailed(tester);

        final badge = drawn(tester);
        final time = tester.getRect(find.byType(MessageMeta));
        expect(badge.size, const Size.square(14));
        expect(badge.left, greaterThanOrEqualTo(time.right));
        expect(bubbleRect(tester).contains(badge.center), isTrue);
        expect(decorationOf(tester).color, const Color(0xFFDB3535));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    for (final scale in [1.0, 1.3]) {
      testWidgets(
        'on Android is centred on the middle of the time\'s digits, as '
        'drawn (text scale $scale)',
        (tester) async {
          final family = await _loadSdkSans(tester);
          if (family == null) {
            markTestSkipped('the SDK sans font is not on this machine');
            return;
          }
          await pumpFailed(tester, textScale: scale, fontFamily: family);

          final time = tester.getRect(find.byType(MessageMeta));
          final badge = drawn(tester);
          final ink = await _InkRows.of(tester);
          final digits = ink.span(
            time,
            (r, g, b) => r > 200 && g > 200 && b > 200,
          );
          final red = ink.span(badge, (r, g, b) => r > 180 && g < 90);
          expect(red.$2 - red.$1, closeTo(14, 0.5));
          expect(
            (red.$1 + red.$2) / 2,
            closeTo((digits.$1 + digits.$2) / 2, 0.5),
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.android),
      );

      testWidgets(
        'on Android its middle is the time\'s digit line, whatever the '
        'font (text scale $scale)',
        (tester) async {
          await pumpFailed(tester, textScale: scale);

          final meta = find.byType(MessageMeta);
          final box = tester.renderObject<RenderBox>(meta);
          final baseline =
              tester.getRect(meta).top +
              box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
          final line =
              baseline -
              MessageMeta.lineMiddleAboveBaseline(TextScaler.linear(scale));
          expect(drawn(tester).center.dy, closeTo(line, 0.5));
        },
        variant: TargetPlatformVariant.only(TargetPlatform.android),
      );
    }

    for (final direction in TextDirection.values) {
      testWidgets('on iOS sits outside the bubble, past its trailing edge '
          'and level with its bottom (${direction.name})', (tester) async {
        await pumpFailed(tester, direction: direction);

        final bubble = bubbleRect(tester);
        final badge = drawn(tester);
        expect(badge.size, const Size.square(22));
        expect(badge.bottom, bubble.bottom);
        switch (direction) {
          case TextDirection.ltr:
            expect(badge.left, bubble.right + 2);
          case TextDirection.rtl:
            expect(badge.right, bubble.left - 2);
        }
        expect(decorationOf(tester).shape, BoxShape.circle);
        expect(decorationOf(tester).color, const Color(0xFFFF3B30));
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    testWidgets(
      'on the desktop sits in the bubble, a circle after the time',
      (tester) async {
        await pumpFailed(tester);

        final badge = drawn(tester);
        final time = tester.getRect(find.byType(MessageMeta));
        expect(badge.size, const Size.square(16));
        expect(badge.left, greaterThanOrEqualTo(time.right));
        expect(bubbleRect(tester).contains(badge.center), isTrue);
        expect(decorationOf(tester).shape, BoxShape.circle);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });
}
