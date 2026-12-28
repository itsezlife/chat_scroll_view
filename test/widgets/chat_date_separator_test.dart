import 'package:chat_scroll_view/src/chat_scroll/chat_data_source.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_day_header_delegate.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_activity.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_common.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_controller.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_floating_header_marker.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_view.dart';
import 'package:chat_scroll_view/src/chat_widgets/render_chat_scroll_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewport_scroll/viewport_scroll.dart';

import '../chat_message.dart';

// ---------------------------------------------------------------------------
// Test fixtures
// ---------------------------------------------------------------------------

class _PreloadedDataSource extends ChatDataSource {
  _PreloadedDataSource(List<IChatMessage> messages) {
    upsertMessages(messages);
    if (messages.isNotEmpty) {
      seedBoundaries(
        oldestKnownId: 0,
        newestKnownId: messages.length - 1,
        reachedOldest: true,
        reachedNewest: true,
      );
    }
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

/// Messages per calendar day in the generated fixture.
const int _perDay = 8;

/// `count` messages, [_perDay] per calendar day starting 2026-01-01.
List<IChatMessage> _generate(int count) => <IChatMessage>[
  for (var i = 0; i < count; i++)
    ChatMessage$User(
      id: i,
      sender: 'User',
      createdAt: DateTime(2026, 1, 1 + i ~/ _perDay, 9, i % _perDay),
      updatedAt: DateTime(2026, 1, 1 + i ~/ _perDay, 9, i % _perDay),
      content: 'content $i',
    ),
];

Widget _harness({
  required ChatDataSource dataSource,
  required ChatScrollController controller,
  bool separators = true,
  bool reverse = false,
  ChatDayHeaderDelegate dayHeaderDelegate = const ChatFadingDayHeader(),
  ChatScrollActivityTiming? scrollActivityTiming,
  ViewportScrollPhysics? physics,
  void Function(DateTime date)? onSeparatorTap,
}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 400,
        height: 600,
        child: ChatScrollView(
          dataSource: dataSource,
          controller: controller,
          reverse: reverse,
          physics: physics,
          dayHeaderDelegate: dayHeaderDelegate,
          scrollActivityTiming: scrollActivityTiming,
          messageBuilder: (context, id, message, status, runLayout) =>
              SizedBox(height: 60, child: Text('msg-$id')),
          dateSeparatorBuilder: separators
              ? (context, bucket, date) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onSeparatorTap == null
                      ? null
                      : () => onSeparatorTap(date),
                  child: SizedBox(
                    height: 24,
                    child: Text('sep-${date.month}-${date.day}'),
                  ),
                )
              : null,
        ),
      ),
    ),
  ),
);

/// Shift content by [dy] (positive moves rows down) and relayout.
Future<void> _shift(
  WidgetTester tester,
  ChatScrollController controller,
  double dy,
) async {
  controller.applyScrollDelta(dy);
  _render(tester).markNeedsLayout();
  await tester.pump();
}

RenderChatScrollView _render(WidgetTester tester) =>
    tester.renderObject<RenderChatScrollView>(find.byType(ChatScrollView));

/// Separator whose label reports what [ChatFloatingHeaderMarker.isInside]
/// answers from its own build context.
class _MarkerProbe extends StatelessWidget {
  const _MarkerProbe(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final role = ChatFloatingHeaderMarker.isInside(context)
        ? 'floating'
        : 'inline';
    return SizedBox(
      height: 24,
      child: Text('sep-${date.month}-${date.day}-$role'),
    );
  }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('ChatScrollView day separators', () {
    testWidgets('inline date separators mark day boundaries', (tester) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(16);
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(count)),
          controller: controller,
        ),
      );
      await tester.pump();

      // jumpTo(16): msg-16 starts day 3 (2026-01-03); msg-24 starts day 4.
      expect(find.text('msg-16'), findsOneWidget);
      expect(find.text('sep-1-3'), findsWidgets);
      expect(find.text('sep-1-4'), findsWidgets);
    });

    testWidgets('a message updated to the next day\'s date gets that day\'s '
        'separator', (tester) async {
      final messages = <IChatMessage>[
        for (var i = 0; i < 3; i++)
          ChatMessage$User(
            id: i,
            sender: 'User',
            createdAt: DateTime(2026, 12, 1, 23, 58, i),
            updatedAt: DateTime(2026, 12, 1, 23, 58, i),
            content: 'content $i',
          ),
      ];
      final source = _PreloadedDataSource(messages);
      final controller = ChatScrollController()..jumpTo(2);
      await tester.pumpWidget(
        _harness(dataSource: source, controller: controller),
      );
      await tester.pump();
      expect(find.text('sep-12-2'), findsNothing);

      // The last row, dated before midnight while it was on its way, takes
      // the date the server stored it at.
      final stored = DateTime(2026, 12, 2, 0, 0, 0, 400);
      source.updateMessage(
        ChatMessage$User(
          id: 2,
          sender: 'User',
          createdAt: stored,
          updatedAt: stored,
          content: 'content 2',
        ),
      );
      await tester.pump();
      expect(find.text('sep-12-2'), findsWidgets);
      expect(find.text('sep-12-1'), findsWidgets);
    });

    testWidgets('no separators and no header when the builder is null', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count - 1);
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(count)),
          controller: controller,
          separators: false,
        ),
      );
      await tester.pump();

      expect(find.textContaining('sep-'), findsNothing);
      expect(_render(tester).debugSnapshot.hasFloatingHeader, isFalse);
    });

    testWidgets('a floating header is present and tracks the topmost day', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(8);
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(count)),
          controller: controller,
        ),
      );
      await tester.pump();
      final ro = _render(tester);

      expect(ro.debugSnapshot.hasFloatingHeader, isTrue);
      // jumpTo(8): msg-8 is the first message of day 2 (2026-01-02).
      expect(ro.debugSnapshot.headerDate, isNotNull);
      expect(ro.debugSnapshot.headerDate!.month, 1);
      expect(ro.debugSnapshot.headerDate!.day, 2);

      // Teleport deep into another day — the header follows.
      controller.jumpTo(80); // 80 ~/ 8 == 10 -> 2026-01-11
      await tester.pump();
      expect(ro.debugSnapshot.headerDate!.day, 11);
    });

    testWidgets('short content hides the floating header in reverse mode', (
      tester,
    ) async {
      const count = 3;
      final controller = ChatScrollController()..jumpTo(count - 1);
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(count)),
          controller: controller,
          reverse: true,
        ),
      );
      await tester.pump();
      expect(_render(tester).debugSnapshot.hasFloatingHeader, isFalse);
    });

    testWidgets('top overscroll keeps floating header viewport-fixed', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(0);
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(count)),
          controller: controller,
        ),
      );
      await tester.pump();
      final ro = _render(tester);
      expect(ro.debugSnapshot.floatingHeaderVisible, isTrue);
      final headerY = ro.debugSnapshot.floatingHeaderOffset;

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ChatScrollView)),
      );
      await gesture.moveBy(const Offset(0, 120));
      await tester.pump();
      expect(
        ro.debugSnapshot.stretchOverscroll,
        greaterThan(0.01),
        reason: 'pull past oldest paints stretch',
      );
      expect(
        ro.debugSnapshot.floatingHeaderVisible,
        isTrue,
        reason: 'header stays painted outside the stretch transform',
      );
      expect(ro.debugSnapshot.floatingHeaderOffset, closeTo(headerY!, 0.5));
      await gesture.up();
    });

    for (final delegate in const <ChatDayHeaderDelegate>[
      ChatFadingDayHeader(),
      ChatPushingDayHeader(),
    ]) {
      testWidgets('top rubber-band overscroll paints one oldest day chip '
          '(${delegate.runtimeType})', (tester) async {
        final controller = ChatScrollController()..jumpTo(0);
        await tester.pumpWidget(
          _harness(
            dataSource: _PreloadedDataSource(_generate(256)),
            controller: controller,
            dayHeaderDelegate: delegate,
            physics: const ViewportScrollPhysics.rubberBand(),
          ),
        );
        await tester.pump();
        final ro = _render(tester);
        final viewportTop = tester.getTopLeft(find.byType(ChatScrollView)).dy;
        // Row 0 opens day 1 with a 24 px inline separator above its body.
        double oldestSeparatorTop() =>
            tester.getTopLeft(find.text('msg-0')).dy - viewportTop - 24;
        bool headerPainted() =>
            ro.debugSnapshot.floatingHeaderVisible &&
            ro.debugSnapshot.floatingHeaderOpacity > 0;
        void expectOneChip(String frame) {
          final separatorTop = oldestSeparatorTop();
          final inlinePainted = ro.debugDividerOpacity(0)! > 0;
          expect(
            headerPainted() && inlinePainted,
            isFalse,
            reason:
                '$frame (separator at $separatorTop): header and inline '
                'separator both paint day 1',
          );
          if (headerPainted()) {
            expect(
              ro.debugSnapshot.floatingHeaderOffset,
              closeTo(separatorTop, 0.5),
              reason: '$frame: header rests above the oldest row',
            );
          }
        }

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(ChatScrollView)),
        );
        for (var i = 0; i < 20; i++) {
          await gesture.moveBy(const Offset(0, 20));
          await tester.pump(const Duration(milliseconds: 32));
          expectOneChip('pull step $i');
        }
        expect(oldestSeparatorTop(), greaterThan(100), reason: 'pulled');

        await gesture.up();
        for (var i = 0; i < 300 && tester.binding.hasScheduledFrame; i++) {
          await tester.pump(const Duration(microseconds: 16667));
          expectOneChip('spring frame $i');
        }
        expect(oldestSeparatorTop(), closeTo(0, 0.01));
        expect(ro.debugSnapshot.floatingHeaderOffset, 0);
      });
    }

    testWidgets('the inline date separator fades out as it nears the top', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(8);
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(count)),
          controller: controller,
        ),
      );
      await tester.pump();
      final ro = _render(tester);

      // jumpTo(8): msg-8 (first of day 2) sits at the very top, inside the
      // floating header's zone — its inline separator is faded out.
      expect(ro.debugDividerOpacity(8), isNotNull);
      expect(ro.debugDividerOpacity(8), lessThan(0.5));

      // msg-16 (first of day 3) is far below — its separator is fully opaque.
      expect(ro.debugDividerOpacity(16), closeTo(1.0, 0.01));

      // The floating header stays pinned — it is never pushed.
      expect(ro.debugSnapshot.floatingHeaderOffset, closeTo(0, 1));

      // Scroll msg-16's separator up into the fade band near the top edge:
      // it is then partially transparent.
      controller.applyScrollDelta(-490);
      ro.markNeedsLayout();
      await tester.pump();
      final fading = ro.debugDividerOpacity(16);
      expect(fading, isNotNull);
      expect(fading, greaterThan(0.1));
      expect(fading, lessThan(0.9));
    });

    testWidgets('several day separators can be visible at once', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(count - 1);
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(count)),
          controller: controller,
        ),
      );
      await tester.pump();

      // A 600px viewport spans more than one ~500px day section: inline
      // dividers for the visible boundaries plus the floating header.
      expect(find.textContaining('sep-'), findsAtLeastNWidgets(2));
    });

    testWidgets('the header date advances while scrolling across days', (
      tester,
    ) async {
      const count = 256;
      final controller = ChatScrollController()..jumpTo(8);
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(count)),
          controller: controller,
        ),
      );
      await tester.pump();
      final ro = _render(tester);
      expect(ro.debugSnapshot.headerDate!.day, 2);

      // A long scroll toward newer messages crosses many day boundaries.
      for (var i = 0; i < 100; i++) {
        controller.applyScrollDelta(-60);
        ro.markNeedsLayout();
        await tester.pump();
      }
      expect(
        ro.debugSnapshot.headerDate!.isAfter(DateTime(2026, 1, 2, 23, 59)),
        isTrue,
        reason: 'the header should follow the topmost message into later days',
      );
    });

    testWidgets('custom groupBy bucket reaches separator builder', (
      tester,
    ) async {
      const count = 24;
      final messages = <IChatMessage>[
        for (var i = 0; i < count; i++)
          ChatMessage$User(
            id: i,
            sender: 'User',
            createdAt: DateTime(2026, 1, 1).add(Duration(hours: i)),
            updatedAt: DateTime(2026, 1, 1).add(Duration(hours: i)),
            content: 'content $i',
          ),
      ];
      final controller = ChatScrollController()..jumpTo(0);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                height: 600,
                child: ChatScrollView(
                  dataSource: _PreloadedDataSource(messages),
                  controller: controller,
                  groupBy: (message) =>
                      message.id < 12 ? 'morning' : 'afternoon',
                  messageBuilder: (context, id, message, status, runLayout) =>
                      SizedBox(height: 60, child: Text('msg-$id')),
                  dateSeparatorBuilder: (context, bucket, date) =>
                      SizedBox(height: 24, child: Text('grp-$bucket')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('grp-morning'), findsWidgets);
      expect(find.text('grp-afternoon'), findsWidgets);
      final ro = _render(tester);
      expect(ro.debugSnapshot.headerBucket, 'morning');
    });

    testWidgets('only the floating header copy reports floating', (
      tester,
    ) async {
      // jumpTo(50): the header pins day 7 over msg-50, and inline separators
      // for later days sit below it.
      final controller = ChatScrollController()..jumpTo(50);
      final builderContextAnswers = <bool>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                height: 600,
                child: ChatScrollView(
                  dataSource: _PreloadedDataSource(_generate(256)),
                  controller: controller,
                  messageBuilder: (context, id, message, status, runLayout) =>
                      SizedBox(height: 60, child: Text('msg-$id')),
                  dateSeparatorBuilder: (context, bucket, date) {
                    builderContextAnswers.add(
                      ChatFloatingHeaderMarker.isInside(context),
                    );
                    return _MarkerProbe(date);
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(_render(tester).debugSnapshot.hasFloatingHeader, isTrue);
      expect(find.textContaining('-floating'), findsOneWidget);
      expect(find.text('sep-1-7-floating'), findsOneWidget);
      expect(find.textContaining('-inline'), findsAtLeastNWidgets(1));
      expect(
        builderContextAnswers,
        allOf(isNotEmpty, everyElement(isFalse)),
        reason: "the builder's own context sits above the marker",
      );
    });

    testWidgets('tap inside the floating header reaches its builder', (
      tester,
    ) async {
      // Regression: the floating header paints on top of messages but used to
      // be excluded from hit-testing — any tap target inside the header
      // builder (jump-to-date pill, dismiss button) was dead and the tap
      // fell through to the message underneath.
      const count = 256;
      // jumpTo(50) so the floating header pins at y=0..24 over msg-50, and
      // every visible inline separator sits well below the header zone.
      final controller = ChatScrollController()..jumpTo(50);
      var headerTaps = 0;
      var messageTaps = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                height: 600,
                child: ChatScrollView(
                  dataSource: _PreloadedDataSource(_generate(count)),
                  controller: controller,
                  messageBuilder: (context, id, message, status, runLayout) =>
                      SizedBox(
                        height: 60,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => messageTaps++,
                          child: Text('msg-$id'),
                        ),
                      ),
                  dateSeparatorBuilder: (context, bucket, date) => SizedBox(
                    height: 24,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => headerTaps++,
                      child: Text('hdr-${date.month}-${date.day}'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // The floating header sits at y=0..24, x=200..600 (Center inside an
      // 800x600 test surface). Tap inside that zone — msg-50 paints under
      // the header at the same position; the header must intercept.
      await tester.tapAt(const Offset(400, 12));
      await tester.pump();
      expect(headerTaps, 1, reason: 'floating header should receive the tap');
      expect(
        messageTaps,
        0,
        reason: 'message under the header must not receive the tap',
      );

      // Sanity: a tap well below the header zone reaches the underlying
      // message, proving messageTaps is wired and the header is not
      // swallowing all taps.
      await tester.tapAt(const Offset(400, 100));
      await tester.pump();
      expect(messageTaps, 1);
      expect(headerTaps, 1, reason: 'no double-count');
    });
  });

  // Geometry: rows are 60 tall, a day-starting row adds a 24 px separator,
  // the header is 24 tall and rests at y = 0. jumpTo(8) puts msg-8 (first of
  // day 2) at the top.
  group('ChatPushingDayHeader', () {
    Future<RenderChatScrollView> pump(
      WidgetTester tester,
      ChatScrollController controller, {
      ChatScrollActivityTiming? scrollActivityTiming,
      void Function(DateTime date)? onSeparatorTap,
    }) async {
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(256)),
          controller: controller,
          dayHeaderDelegate: const ChatPushingDayHeader(),
          scrollActivityTiming: scrollActivityTiming,
          onSeparatorTap: onSeparatorTap,
        ),
      );
      await tester.pump();
      return _render(tester);
    }

    testWidgets('the header stands in for a separator at the rest line', (
      tester,
    ) async {
      final controller = ChatScrollController()..jumpTo(8);
      final ro = await pump(tester, controller);

      expect(ro.debugSnapshot.headerDate, DateTime(2026, 1, 2, 9));
      expect(ro.debugSnapshot.floatingHeaderOffset, 0);
      expect(ro.debugDividerOpacity(8), 0, reason: 'inline hides under it');
      expect(ro.debugDividerOpacity(16), 1);
    });

    testWidgets('the next separator pushes the header up as it rises', (
      tester,
    ) async {
      final controller = ChatScrollController()..jumpTo(8);
      final ro = await pump(tester, controller);

      // msg-8's separator at y = 10: the header (day 1 now) is pushed so its
      // bottom touches the separator's top.
      await _shift(tester, controller, 10);
      expect(ro.debugSnapshot.headerDate?.day, 1);
      expect(ro.debugSnapshot.floatingHeaderOffset, closeTo(-14, 0.01));
      expect(ro.debugDividerOpacity(8), 1);

      // A full extent below the rest line: the header rests again.
      await _shift(tester, controller, 20);
      expect(ro.debugSnapshot.floatingHeaderOffset, 0);
    });

    testWidgets('without an activity clock the header never hides', (
      tester,
    ) async {
      final controller = ChatScrollController()..jumpTo(8);
      final ro = await pump(tester, controller);
      await _shift(tester, controller, 10);

      await tester.pump(const Duration(seconds: 5));
      expect(ro.debugSnapshot.scrollActivity, 1);
      expect(ro.debugSnapshot.floatingHeaderOpacity, 1);
    });

    testWidgets('with an activity clock the header hides once idle and '
        'returns on drag', (tester) async {
      final taps = <int>[];
      final controller = ChatScrollController()..jumpTo(8);
      final ro = await pump(
        tester,
        controller,
        scrollActivityTiming: const ChatScrollActivityTiming(),
        onSeparatorTap: (date) => taps.add(date.day),
      );
      await _shift(tester, controller, 10);

      // The list opened with the header standing in for msg-8's separator.
      // The shift ends that, so the header hides after the 500 ms idle delay
      // and a 150 ms fade.
      await tester.pump(const Duration(milliseconds: 150));
      expect(ro.debugSnapshot.floatingHeaderOpacity, 1);
      await tester.tapAt(const Offset(400, 5));
      expect(taps, <int>[1], reason: 'a visible header takes the tap');

      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 150));
      expect(ro.debugSnapshot.scrollActivity, 0);
      expect(ro.debugSnapshot.floatingHeaderOpacity, 0);
      expect(
        find.text('sep-1-1'),
        findsOneWidget,
        reason: 'the header stays built while hidden',
      );
      expect(
        tester.layers.whereType<OpacityLayer>().where((l) => l.alpha! < 255),
        isEmpty,
        reason: 'a hidden header is skipped, not painted at alpha 0',
      );
      await tester.tapAt(const Offset(400, 5));
      expect(taps, <int>[1], reason: 'a hidden header takes no input');

      final gesture = await tester.startGesture(const Offset(400, 300));
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(ro.debugSnapshot.scrollActivity, 1);

      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 499));
      expect(
        ro.debugSnapshot.scrollActivity,
        1,
        reason: '500 ms user idle delay',
      );
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 150));
      expect(ro.debugSnapshot.scrollActivity, 0);
    });

    testWidgets('the list opens with the header hidden', (tester) async {
      final controller = ChatScrollController()..jumpTo(9);
      final ro = await pump(
        tester,
        controller,
        scrollActivityTiming: const ChatScrollActivityTiming(),
      );

      await tester.pump(const Duration(milliseconds: 150));
      expect(ro.debugSnapshot.headerDate?.day, 2);
      expect(ro.debugSnapshot.scrollActivity, 0);
      expect(ro.debugSnapshot.floatingHeaderOpacity, 0);
    });

    testWidgets('an idle header stays while it stands in for a separator', (
      tester,
    ) async {
      final controller = ChatScrollController()..jumpTo(8);
      final ro = await pump(
        tester,
        controller,
        scrollActivityTiming: const ChatScrollActivityTiming(),
      );

      await tester.pump(const Duration(seconds: 2));
      expect(
        ro.debugSnapshot.scrollActivity,
        1,
        reason: 'pinned while standing in',
      );
      expect(ro.debugSnapshot.floatingHeaderOpacity, 1);
      expect(ro.debugDividerOpacity(8), 0);
    });

    testWidgets('scrolling away from a standing-in header does not blink', (
      tester,
    ) async {
      final controller = ChatScrollController()..jumpTo(8);
      final ro = await pump(
        tester,
        controller,
        scrollActivityTiming: const ChatScrollActivityTiming(),
      );
      await tester.pump(const Duration(seconds: 2));

      await _shift(tester, controller, 10);
      expect(ro.debugSnapshot.floatingHeaderOffset, closeTo(-14, 0.01));
      expect(ro.debugSnapshot.floatingHeaderOpacity, 1);
      await tester.pump(const Duration(milliseconds: 16));
      expect(ro.debugSnapshot.floatingHeaderOpacity, 1);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        ro.debugSnapshot.floatingHeaderOpacity,
        0,
        reason: 'then idles out',
      );
    });

    // The pushing policy relies on this: the oldest row rests at the rest
    // line, so the oldest separator never pushes a header showing its own
    // day.
    testWidgets('at the oldest message the header stands in for its '
        'separator', (tester) async {
      await tester.pumpWidget(
        _harness(
          dataSource: _PreloadedDataSource(_generate(9)),
          controller: ChatScrollController(),
          dayHeaderDelegate: const ChatPushingDayHeader(),
        ),
      );
      await tester.pump();
      final ro = _render(tester);

      expect(ro.debugSnapshot.headerDate?.day, 1);
      expect(ro.debugSnapshot.floatingHeaderOffset, 0);
      expect(ro.debugSnapshot.floatingHeaderOpacity, 1);
      expect(ro.debugDividerOpacity(0), 0);
    });
  });
}
