/// Goldens of presence on screen: every send action mark at three moments
/// of its loop, a chat list row whose preview gave way to a send action
/// (left to right and right to left) with the online dot, and the dot
/// halfway in.
///
/// Drawn with the test font (every glyph a square): they check geometry and
/// the token colours. Regenerate with `scripts/goldens --update` (baselines
/// are the CI runner's).
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';

import '../chat_list/chat_list_support.dart';

const _blue = Color(0xFF298ACF);

/// One mark, drawn 4 times its size, [at] into its loop.
class _Mark extends StatelessWidget {
  const _Mark(this.animation, this.at);

  final SendActionAnimation animation;
  final Duration at;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 96,
    child: Center(
      child: Transform.scale(
        scale: 4,
        child: CustomPaint(
          size: animation.size,
          painter: SendActionPainter(
            animation: animation,
            color: _blue,
            elapsed: ValueNotifier(at),
          ),
        ),
      ),
    ),
  );
}

void main() {
  useGoldenBaselines(
    'test/presence/presence_golden_test.dart',
    tolerance: 0.01,
  );

  testWidgets('every mark at the start, a third and two thirds of its loop', (
    tester,
  ) async {
    // Each mark's loop: dots, arcs 800; chevrons 500; the round dot 800
    // (there and back); the eyes 1000 (a look and its hold).
    const loops = {
      SendActionAnimation.dots: 800,
      SendActionAnimation.record: 800,
      SendActionAnimation.upload: 500,
      SendActionAnimation.round: 800,
      SendActionAnimation.eyes: 1000,
    };
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: const ValueKey('marks'),
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final third in const [0, 1, 2])
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final MapEntry(key: animation, value: loop)
                            in loops.entries)
                          _Mark(
                            animation,
                            Duration(milliseconds: loop * third ~/ 3),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byKey(const ValueKey('marks')),
      matchesGoldenFile('goldens/presence_marks.png'),
    );
  });

  for (final rtl in [false, true]) {
    testWidgets(
      'a row typing, online, ${rtl ? 'right to left' : 'left to '
                'right'}',
      (tester) async {
        await tester.pumpWidget(
          chatListHost(
            Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: RepaintBoundary(
                key: const ValueKey('row'),
                child: ChatListRowCell(
                  row: ChatListRow.of(chat(1, title: 'Anna', unread: 2)),
                  now: chatListNow,
                  activity: const ChatActivityLabel(
                    'typing',
                    indicator: SendActionAnimation.dots,
                  ),
                  online: true,
                ),
              ),
            ),
            height: 72,
          ),
        );
        await tester.pump(const Duration(milliseconds: 320));
        await expectLater(
          find.byKey(const ValueKey('row')),
          matchesGoldenFile(
            'goldens/presence_row_typing_${rtl ? 'rtl' : 'ltr'}.png',
          ),
        );
      },
    );
  }

  testWidgets('the dot halfway in', (tester) async {
    Widget row({required bool online}) => chatListHost(
      RepaintBoundary(
        key: const ValueKey('row'),
        child: ChatListRowCell(
          row: ChatListRow.of(chat(1, title: 'Anna')),
          now: chatListNow,
          online: online,
        ),
      ),
      height: 72,
    );
    await tester.pumpWidget(row(online: false));
    await tester.pumpWidget(row(online: true));
    await tester.pump(const Duration(milliseconds: 75));
    await expectLater(
      find.byKey(const ValueKey('row')),
      matchesGoldenFile('goldens/presence_dot_half.png'),
    );
    await tester.pumpAndSettle();
  });
}
