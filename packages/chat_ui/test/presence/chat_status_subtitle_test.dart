import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _strings = ChromeStringsPresets.english;
const _online = ChatSubtitle('online', active: true);
const _lastSeen = ChatSubtitle('last seen at 14:05');
final _typing = ChatSubtitle.activity(
  const ChatActivityLabel('typing', indicator: SendActionAnimation.dots),
);

final class _Host {
  _Host(this.tester);

  final WidgetTester tester;
  final connection = ValueNotifier(ConnectionStatus.online);

  Future<void> show(
    ChatSubtitle? subtitle, {
    StatusLineMotion motion = StatusLineMotion.android,
    bool withConnection = true,
  }) => tester.pumpWidget(
    MaterialApp(
      home: ChromeThemeScope(
        palette: const ChromePalette.light(),
        child: ChromeStringsScope(
          strings: _strings,
          child: ChromeTextRoot(
            child: Align(
              alignment: Alignment.topLeft,
              child: ChatStatusSubtitle(
                subtitle: subtitle,
                connection: withConnection ? connection : null,
                motion: motion,
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Color colorOf(String text) =>
      tester.widget<Text>(find.text(text)).style!.color!;

  double get width => tester.getSize(find.byType(ChatStatusSubtitle)).width;
}

void main() {
  late _Host host;

  testWidgets('a status reads in the quiet colour, online in the activity '
      'colour', (tester) async {
    host = _Host(tester);
    addTearDown(host.connection.dispose);
    await host.show(_lastSeen);
    expect(host.colorOf('last seen at 14:05'), const Color(0xFF5F666D));
    await host.show(_online);
    expect(host.colorOf('online'), ChatListTokens.android.activity);
    expectChromeText(tester, within: find.byType(ChatStatusSubtitle));
  });

  testWidgets('a send action leads with its mark, 4 before the words', (
    tester,
  ) async {
    host = _Host(tester);
    addTearDown(host.connection.dispose);
    await host.show(_typing);
    final mark = tester.getRect(find.byType(SendActionIndicator));
    final words = tester.getRect(find.text('typing'));
    expect(mark.size, SendActionAnimation.dots.size);
    expect(words.left - mark.right, 4);
    expect(mark.center.dy, moreOrLessEquals(words.center.dy, epsilon: 0.5));
    expect(host.colorOf('typing'), ChatListTokens.android.activity);
    expect(
      tester
          .widget<SendActionIndicator>(find.byType(SendActionIndicator))
          .color,
      ChatListTokens.android.activity,
    );
  });

  testWidgets('a round video mark sits in the header as in a row: its box '
      'at the top of an 18 slot centred on the words', (tester) async {
    host = _Host(tester);
    addTearDown(host.connection.dispose);
    await host.show(
      ChatSubtitle.activity(
        const ChatActivityLabel(
          'recording a video',
          indicator: SendActionAnimation.round,
        ),
      ),
    );
    final mark = tester.getRect(find.byType(SendActionIndicator));
    final words = tester.getRect(find.text('recording a video'));
    // The dot is drawn 9 down its 10 high box, so the box's top stands 9
    // above the slot's middle: the dot's centre on the words' middle.
    expect(mark.top + 9, moreOrLessEquals(words.center.dy, epsilon: 0.5));
  });

  group('the default motion', () {
    testWidgets('swaps the words at once and eases the width over 380', (
      tester,
    ) async {
      host = _Host(tester);
      addTearDown(host.connection.dispose);
      await host.show(_online);
      final narrow = host.width;
      await host.show(_lastSeen);
      // The new words, whole, on the very next frame; the old ones gone.
      expect(find.text('last seen at 14:05'), findsOneWidget);
      expect(find.text('online'), findsNothing);
      final wide = tester.getSize(find.text('last seen at 14:05')).width;
      expect(host.width, narrow);
      await tester.pump(const Duration(milliseconds: 190));
      final half = host.width;
      expect(half, greaterThan(narrow));
      expect(half, lessThan(wide));
      // Ease out quint: past 90% of the way at half the time.
      expect(
        (half - narrow) / (wide - narrow),
        moreOrLessEquals(Curves.easeOutQuint.transform(0.5), epsilon: 0.01),
      );
      await tester.pump(const Duration(milliseconds: 190));
      expect(host.width, wide);
    });

    testWidgets('the connection status takes the line the same way', (
      tester,
    ) async {
      host = _Host(tester);
      addTearDown(host.connection.dispose);
      await host.show(_typing);
      host.connection.value = ConnectionStatus.connecting;
      await tester.pump();
      expect(find.text(_strings.connection.connecting), findsOneWidget);
      expect(find.text('typing'), findsNothing);
      await tester.pumpAndSettle();
      host.connection.value = ConnectionStatus.online;
      await tester.pump();
      expect(find.text('typing'), findsOneWidget);
    });

    testWidgets('at no motion nothing eases', (tester) async {
      host = _Host(tester);
      addTearDown(host.connection.dispose);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          home: ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: ChromeMotionScope(
              speed: ChromeMotionSpeed.instant,
              child: ChromeStringsScope(
                strings: _strings,
                child: const Align(
                  alignment: Alignment.topLeft,
                  child: ChatStatusSubtitle(subtitle: _online),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(AnimatedSize), findsNothing);
    });
  });

  testWidgets('the ios look slides the old words down and the new ones in '
      'from above, fading, over 200', (tester) async {
    host = _Host(tester);
    addTearDown(host.connection.dispose);
    await host.show(_online, motion: StatusLineMotion.ios);
    final top = tester.getTopLeft(find.text('online')).dy;
    await host.show(_lastSeen, motion: StatusLineMotion.ios);
    await tester.pump(const Duration(milliseconds: 100));
    // Halfway on the ease in and out: each 2 off its place, half shown.
    expect(tester.getTopLeft(find.text('online')).dy, top + 2);
    expect(tester.getTopLeft(find.text('last seen at 14:05')).dy, top - 2);
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester
          .widget<Opacity>(
            find.ancestor(
              of: find.text('online'),
              matching: find.byType(Opacity),
            ),
          )
          .opacity,
      0,
    );
    await tester.pumpAndSettle();
    expect(find.text('online'), findsNothing);
    expect(tester.getTopLeft(find.text('last seen at 14:05')).dy, top);
  });

  testWidgets('only the connection status is a live region', (tester) async {
    host = _Host(tester);
    addTearDown(host.connection.dispose);
    await host.show(_typing);
    expect(
      tester.getSemantics(find.text('typing')),
      isNot(isSemantics(isLiveRegion: true)),
    );
    host.connection.value = ConnectionStatus.waitingForNetwork;
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text(_strings.connection.waitingForNetwork)),
      isSemantics(
        label: _strings.connection.waitingForNetwork,
        isLiveRegion: true,
      ),
    );
  });

  testWidgets('no subtitle shows nothing', (tester) async {
    host = _Host(tester);
    addTearDown(host.connection.dispose);
    await host.show(null, withConnection: false);
    expect(find.byType(Text), findsNothing);
  });
}
