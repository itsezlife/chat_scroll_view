/// A failed message's meta row sits where a sent message's does: the error
/// badge after the time adds no height, so the time's baseline is the same
/// with and without it; and the time's line, as tall as its font, ends
/// `MetaOnBodyLine.lineBottomDrop` below the body's last line, as tall
/// as its font. With a sans whose descent is 0.244 em that puts a 11 pt
/// time's baseline about 4 points below a 15 pt body's.
///
/// **Seam:** a `MessageBubble` bound to a `AppOutbox` (fake transfers,
/// a fake server that accepts or rejects the send), observed through the
/// laid-out render boxes and the drawn pixels.
library;

import 'dart:ui' as ui;

import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/failed_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _shot = ValueKey('bubble');

const _text = 'Hil';

/// The bottom, in global points, of the bright ink in [rect] of the pumped
/// bubble, drawn at 4 pixels a point.
Future<double> _inkBottom(WidgetTester tester, Rect rect) async {
  const ratio = 4.0;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_shot),
  );
  final pixels = (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
  final width = (boundary.size.width * ratio).round();
  final origin = boundary.localToGlobal(Offset.zero);
  final local = rect.shift(-origin);
  double? bottom;
  for (
    var y = (local.top * ratio).floor();
    y < (local.bottom * ratio).ceil();
    y++
  ) {
    for (
      var x = (local.left * ratio).floor();
      x < (local.right * ratio).ceil();
      x++
    ) {
      final i = (y * width + x) * 4;
      if (pixels[i] > 200 && pixels[i + 1] > 200 && pixels[i + 2] > 200) {
        bottom = (y + 1) / ratio;
        break;
      }
    }
  }
  return bottom! + origin.dy;
}

void main() {
  const chat = ChatId('c1');

  Future<void> pumpBubble(
    WidgetTester tester, {
    required bool failed,
    required double textScale,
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
    if (failed) server.script(chat, ChatServerScript.reject);
    final position = bound.sendText(_text)!.position;
    // The server answers on a timer.
    await tester.pump(const Duration(milliseconds: 50));
    expect(bound.binding.isFailedAt(position), failed);
    expect(bound.binding.isSendingAt(position), isFalse);
    final selection = ChatSelectionController();
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: RepaintBoundary(
                key: _shot,
                child: MessageBubble(
                  isOutgoing: true,
                  message: source.getMessage(position)!,
                  selection: selection,
                  delivery: MessageDelivery$Outbox(bound),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(FailedBadge), failed ? findsOneWidget : findsNothing);
  }

  final body = find.byWidgetPredicate(
    (widget) => widget.runtimeType.toString() == '_RegisteredChatMdBody',
  );
  final meta = find.byType(MessageMeta);

  // The time's baseline as laid out, below the body's top.
  double timeBaselineBelowBody(WidgetTester tester) {
    final box = tester.renderObject<RenderBox>(meta);
    final baseline = box.getDryBaseline(
      box.constraints,
      TextBaseline.alphabetic,
    )!;
    return tester.getRect(meta).top + baseline - tester.getRect(body).top;
  }

  for (final scale in [1.0, 1.3]) {
    testWidgets(
      'the time\'s baseline is a sent message\'s (text scale $scale)',
      (tester) async {
        await pumpBubble(tester, failed: false, textScale: scale);
        final sent = timeBaselineBelowBody(tester);
        await pumpBubble(tester, failed: true, textScale: scale);
        expect(timeBaselineBelowBody(tester), closeTo(sent, 0.5));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    // Each glyph of the test font fills its font's line box, from ascent
    // to descent, so the bottom of a label's ink is the bottom of its line
    // as tall as its font.
    testWidgets(
      'the time\'s line ends a fixed drop below the body\'s last line, sent '
      'or failed (text scale $scale)',
      (tester) async {
        for (final failed in [false, true]) {
          await pumpBubble(tester, failed: failed, textScale: scale);
          final time = await _inkBottom(tester, tester.getRect(meta));
          final text = await _inkBottom(tester, tester.getRect(body));
          expect(
            time - text,
            closeTo(MetaOnBodyLine.lineBottomDrop, 0.5),
            reason: failed ? 'failed' : 'sent',
          );
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }
}
