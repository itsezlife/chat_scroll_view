/// The chat's header: back, the chat's name with its subtitle giving way to
/// the connection's status, and the more-options menu, each guarded against
/// a burst of taps.
library;

import 'package:chat_scroll_view_example/src/common/widgets/glass_header.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/chat_header.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ValueNotifier<ConnectionStatus> status;

  setUp(() => status = ValueNotifier(ConnectionStatus.online));
  tearDown(() => status.dispose());

  // No Material under the header, as over the chat: the text must carry the
  // chrome's own style, not inherit one.
  Future<void> pump(
    WidgetTester tester, {
    String title = 'Design review',
    String? subtitle = '24 members',
    Future<bool> Function()? onBack,
    VoidCallback? onSearch,
    List<ChatHeaderMenuEntry> menu = const [],
    double textScale = 1,
    Size size = const Size(400, 800),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ChatHeader(
                    title: title,
                    subtitle: subtitle,
                    status: status,
                    avatarColor: const Color(0xFF5E9E8A),
                    onBack: onBack,
                    onSearch: onSearch,
                    menu: menu,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shows the title with its subtitle in the chrome text', (
    tester,
  ) async {
    await pump(tester, onBack: () async => true, onSearch: () {});

    expect(find.text('Design review'), findsOneWidget);
    expect(find.text('24 members'), findsOneWidget);
    expect(find.byKey(ChatHeader.backKey), findsOneWidget);
    expect(find.byKey(ChatHeader.searchKey), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChatHeader));
    final header = tester.getRect(find.byType(GlassHeaderBar));
    expect(header.height, GlassHeaderMetrics.barHeight);
  });

  testWidgets('the subtitle gives way to the connection status while not '
      'online, and comes back; the title stays', (tester) async {
    await pump(tester);

    status.value = ConnectionStatus.connecting;
    await tester.pumpAndSettle();
    expect(find.text('Connecting…'), findsOneWidget);
    expect(find.text('24 members'), findsNothing);
    expect(find.text('Design review'), findsOneWidget);

    status.value = ConnectionStatus.waitingForNetwork;
    await tester.pumpAndSettle();
    expect(find.text('Waiting for network…'), findsOneWidget);

    status.value = ConnectionStatus.online;
    await tester.pumpAndSettle();
    expect(find.text('24 members'), findsOneWidget);
    expect(find.text('Waiting for network…'), findsNothing);
  });

  testWidgets('a chat without a subtitle shows the status alone', (
    tester,
  ) async {
    await pump(tester, subtitle: null);
    expect(find.text('Updating…'), findsNothing);

    status.value = ConnectionStatus.updating;
    await tester.pumpAndSettle();

    expect(find.text('Updating…'), findsOneWidget);
  });

  testWidgets('no back button on a first page, no menu button without rows', (
    tester,
  ) async {
    await pump(tester);

    expect(find.byKey(ChatHeader.backKey), findsNothing);
    expect(find.byKey(ChatHeader.menuKey), findsNothing);
  });

  testWidgets('a burst of taps on back leaves once', (tester) async {
    var backs = 0;
    await pump(
      tester,
      onBack: () async {
        backs++;
        return true;
      },
    );

    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(ChatHeader.backKey));
      await tester.pump(const Duration(milliseconds: 30));
    }

    expect(backs, 1);
  });

  testWidgets('a back that did not leave lets the next one through', (
    tester,
  ) async {
    var backs = 0;
    await pump(
      tester,
      onBack: () async {
        backs++;
        return false;
      },
    );

    await tester.tap(find.byKey(ChatHeader.backKey));
    await tester.pump();
    await tester.tap(find.byKey(ChatHeader.backKey));
    await tester.pump();

    expect(backs, 2);
  });

  testWidgets('the menu opens its rows; a row closes it and runs once', (
    tester,
  ) async {
    var chosen = 0;
    await pump(
      tester,
      menu: [
        ChatHeaderMenuEntry(
          id: 'debug',
          icon: Icons.bug_report_outlined,
          label: 'Debug tools',
          onSelected: () {
            chosen++;
          },
        ),
      ],
    );

    await tester.tap(find.byKey(ChatHeader.menuKey));
    await tester.pumpAndSettle();
    expect(find.text('Debug tools'), findsOneWidget);
    expectChromeText(
      tester,
      within: find.byKey(ChatHeaderMenu.entryKey('debug')),
    );

    await tester.tap(find.byKey(ChatHeaderMenu.entryKey('debug')));
    await tester.pumpAndSettle();

    expect(chosen, 1);
    expect(find.text('Debug tools'), findsNothing);
  });

  testWidgets('a burst of taps on the menu button opens one menu', (
    tester,
  ) async {
    await pump(
      tester,
      menu: [
        ChatHeaderMenuEntry(
          id: 'settings',
          icon: Icons.settings_outlined,
          label: 'Settings',
          onSelected: () {},
        ),
      ],
    );

    // The first tap opens the menu; the next ones reach the button's
    // callback directly, as taps landing before the menu's barrier does.
    await tester.tap(find.byKey(ChatHeader.menuKey));
    final button = tester.widget<GlassHeaderButton>(
      find.byKey(ChatHeader.menuKey),
    );
    for (var i = 0; i < 4; i++) {
      button.onPressed!();
    }
    await tester.pumpAndSettle();

    expect(find.byKey(ChatHeaderMenu.entryKey('settings')), findsOneWidget);
  });

  testWidgets('a dismissed menu lets the button open it again', (tester) async {
    await pump(
      tester,
      menu: [
        ChatHeaderMenuEntry(
          id: 'settings',
          icon: Icons.settings_outlined,
          label: 'Settings',
          onSelected: () {},
        ),
      ],
    );

    await tester.tap(find.byKey(ChatHeader.menuKey));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 700));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsNothing);

    await tester.tap(find.byKey(ChatHeader.menuKey));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('a long title at a phone width and a large text scale does '
      'not overflow', (tester) async {
    await pump(
      tester,
      title: 'A chat with a name far longer than any header has room for',
      subtitle: '1 234 567 subscribers and some more words',
      onBack: () async => true,
      onSearch: () {},
      menu: [
        ChatHeaderMenuEntry(
          id: 'settings',
          icon: Icons.settings_outlined,
          label: 'Settings',
          onSelected: () {},
        ),
      ],
      textScale: 2,
      size: const Size(320, 640),
    );

    expect(tester.takeException(), isNull);
    final menu = tester.getRect(find.byKey(ChatHeader.menuKey));
    expect(menu.right, lessThanOrEqualTo(320));
  });
}
