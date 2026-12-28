/// The header panel stack as it is drawn.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

HeaderPanelRow _row(
  HeaderPanelKind kind, {
  double height = 40,
  double? extent,
  VoidCallback? onTap,
  VoidCallback? onBuild,
}) => HeaderPanelRow(
  id: kind.name,
  kind: kind,
  extent: extent,
  builder: (_) {
    onBuild?.call();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(height: height, child: Text(kind.name)),
    );
  },
);

void main() {
  late HeaderPanelController stack;

  HeaderPanelController open(
    WidgetTester tester,
    List<HeaderPanelRow> rows, {
    HeaderPanelPolicy policy = HeaderPanelPolicy.androidChat,
  }) =>
      stack = HeaderPanelController(vsync: tester, policy: policy, rows: rows);

  Widget host({
    HeaderPanelStyle style = HeaderPanelStyle.androidChat,
    HeaderPanelCardBuilder? cardBuilder,
    ChromePalette palette = const ChromePalette.light(),
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    VoidCallback? onUnder,
  }) => MediaQuery(
    data: const MediaQueryData(),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: ChromeThemeScope(
        palette: palette,
        child: ChromeMotionScope(
          speed: speed,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onUnder,
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: HeaderPanelStack(
                  controller: stack,
                  style: style,
                  cardBuilder: cardBuilder,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Finder rowOf(HeaderPanelKind kind) => find.byKey(ValueKey<Object>(kind.name));

  testWidgets('its rows stand on one card inside the padding, at the height '
      'it reports', (tester) async {
    open(tester, [
      _row(HeaderPanelKind.playing, height: 36),
      _row(HeaderPanelKind.pinned, height: 48),
    ]);
    addTearDown(stack.dispose);
    await tester.pumpWidget(host());
    await tester.pump();
    expect(stack.height.value, 98);
    expect(tester.getSize(find.byType(HeaderPanelStack)), const Size(800, 98));
    expect(
      tester.getRect(find.byType(GlassSurface)),
      const Rect.fromLTRB(7, 7, 793, 91),
    );
    expect(
      tester.getRect(rowOf(HeaderPanelKind.pinned)),
      const Rect.fromLTRB(7, 7, 793, 55),
    );
    expect(
      tester.getRect(rowOf(HeaderPanelKind.playing)),
      const Rect.fromLTRB(7, 55, 793, 91),
    );
    final glass = tester.widget<GlassSurface>(find.byType(GlassSurface));
    expect(glass.cornerRadius, 18);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'no motion');
  });

  testWidgets('a row with a known extent is there in the first frame', (
    tester,
  ) async {
    open(tester, [_row(HeaderPanelKind.playing, extent: 36)]);
    addTearDown(stack.dispose);
    expect(stack.height.value, 50);
    await tester.pumpWidget(host());
    expect(tester.getRect(rowOf(HeaderPanelKind.playing)).height, 36);
    expect(find.text('playing').hitTestable(), findsOneWidget);
  });

  testWidgets('no frame of a motion builds a row again; another row for it '
      'does', (tester) async {
    var builds = 0;
    final pinned = _row(HeaderPanelKind.pinned, onBuild: () => builds++);
    open(tester, [pinned]);
    addTearDown(stack.dispose);
    await tester.pumpWidget(host());
    await tester.pump();
    builds = 0;
    stack.update([pinned, _row(HeaderPanelKind.playing)]);
    await tester.pumpAndSettle();
    expect(builds, 0);
    stack.update([_row(HeaderPanelKind.pinned, onBuild: () => builds++)]);
    await tester.pump();
    expect(builds, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('a row that is leaving takes no tap of a burst, and the card '
      'lets none through to the list', (tester) async {
    var closes = 0;
    var under = 0;
    final pinned = _row(HeaderPanelKind.pinned);
    late final HeaderPanelRow playing;
    playing = _row(
      HeaderPanelKind.playing,
      onTap: () {
        closes++;
        stack.update([pinned]);
      },
    );
    open(tester, [pinned, playing]);
    addTearDown(stack.dispose);
    await tester.pumpWidget(host(onUnder: () => under++));
    await tester.pump();
    final at = tester.getCenter(rowOf(HeaderPanelKind.playing));
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 5));
    }
    expect(closes, 1);
    expect(under, 0);
    await tester.pumpAndSettle();
    await tester.tapAt(at);
    expect(under, 1, reason: 'the list has its place back');
  });

  testWidgets('a leaving row is not announced', (tester) async {
    final semantics = tester.ensureSemantics();
    final pinned = _row(HeaderPanelKind.pinned);
    open(tester, [pinned, _row(HeaderPanelKind.playing)]);
    addTearDown(stack.dispose);
    await tester.pumpWidget(host());
    await tester.pump();
    expect(find.semantics.byLabel('playing'), findsOne);
    stack.update([pinned]);
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('playing'), findsOneWidget);
    expect(find.semantics.byLabel('playing'), findsNothing);
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets('a row slides in from above its place on the web, and opens '
      'in it on a desktop', (tester) async {
    final pinned = _row(HeaderPanelKind.pinned, extent: 40);
    final playing = _row(HeaderPanelKind.playing, extent: 40);
    for (final (policy, top, height) in [
      (HeaderPanelPolicy.webApp, lessThan(0), equals(40)),
      (HeaderPanelPolicy.desktop, equals(0), lessThan(40)),
    ]) {
      open(tester, [pinned], policy: policy);
      await tester.pumpWidget(host(style: HeaderPanelStyle.desktop));
      stack.update([pinned, playing]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final rect = tester.getRect(rowOf(HeaderPanelKind.playing));
      expect(rect.top, top);
      expect(rect.height, height);
      expect(
        tester.getRect(rowOf(HeaderPanelKind.pinned)).top,
        stack.height.value - 40,
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      stack.dispose();
    }
  });

  testWidgets('the scope\'s instant speed takes the motion away', (
    tester,
  ) async {
    open(tester, [_row(HeaderPanelKind.pinned, extent: 40)]);
    addTearDown(stack.dispose);
    await tester.pumpWidget(host(speed: ChromeMotionSpeed.instant));
    stack.update(const []);
    expect(stack.height.value, 0);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  group('the look is replaceable:', () {
    final rows = [
      _row(HeaderPanelKind.pinned, extent: 40),
      _row(HeaderPanelKind.playing, extent: 40),
    ];

    testWidgets('the separator is the palette\'s', (tester) async {
      open(tester, rows);
      addTearDown(stack.dispose);
      const mine = Color(0xFF00FF00);
      await tester.pumpWidget(
        host(palette: const ChromePalette.light().copyWith(separator: mine)),
      );
      final line = find.descendant(
        of: find.byType(HeaderPanelStack),
        matching: find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == mine,
        ),
      );
      expect(line, findsOneWidget, reason: 'none over the first row');
      expect(tester.getTopLeft(line), const Offset(7, 47));
    });

    testWidgets('the style is a value', (tester) async {
      open(tester, rows);
      addTearDown(stack.dispose);
      await tester.pumpWidget(
        host(style: HeaderPanelStyle.iOS.copyWith(cornerRadius: 9)),
      );
      expect(
        tester.widget<GlassSurface>(find.byType(GlassSurface)).cornerRadius,
        9,
      );
    });

    testWidgets('the card is the host\'s', (tester) async {
      open(tester, rows);
      addTearDown(stack.dispose);
      await tester.pumpWidget(
        host(
          cardBuilder: (context, controller, cornerRadius, rows) => ColoredBox(
            key: const ValueKey('mine'),
            color: const Color(0xFF123456),
            child: rows,
          ),
        ),
      );
      expect(find.byType(GlassSurface), findsNothing);
      expect(
        tester.getSize(find.byKey(const ValueKey('mine'))),
        const Size(786, 80),
      );
    });
  });

  test('the styles by platform', () {
    const web = HeaderPanelStyle.webApp;
    for (final platform in TargetPlatform.values) {
      final (chat, list) = switch (platform) {
        TargetPlatform.android || TargetPlatform.fuchsia => (
          HeaderPanelStyle.androidChat,
          HeaderPanelStyle.androidList,
        ),
        TargetPlatform.iOS => (HeaderPanelStyle.iOS, HeaderPanelStyle.iOSList),
        _ => (HeaderPanelStyle.desktop, HeaderPanelStyle.desktop),
      };
      expect(HeaderPanelStyle.chat(platform, web: false), chat);
      expect(HeaderPanelStyle.list(platform, web: false), list);
      expect(HeaderPanelStyle.chat(platform, web: true), web);
      expect(HeaderPanelStyle.list(platform, web: true), web);
    }
  });
}
