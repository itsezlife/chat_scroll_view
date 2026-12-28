/// The chat's header in its three modes: the chat (back, the chat's name
/// with its subtitle giving way to the connection's status, search and the
/// more-options menu), the search and the message selection, each control
/// guarded against a burst of taps.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatScrollController;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/theme/glass_header_metrics.dart';
import 'package:chat_scroll_view_example/src/common/widget/glass_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_header_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_header_action.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header_motion.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_search_field.dart';
import 'package:chat_ui/chat_ui.dart' show ChatHeaderController;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:control/control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_l10n.dart';

const _fieldKey = ValueKey<String>('field');

final class _Commands implements ChatHeaderCommands {
  _Commands(this._back, this._search);

  final Future<bool> Function()? _back;
  final VoidCallback? _search;

  @override
  Future<bool> back() async => await _back?.call() ?? false;

  @override
  void openSearch() => _search?.call();

  @override
  void onMenu({required bool open}) {}
}

void main() {
  late ValueNotifier<ConnectionStatus> status;
  late ChatHeaderController<ChatHeaderAction> header;

  setUp(() {
    status = ValueNotifier(ConnectionStatus.online);
    header = ChatHeaderController();
  });
  tearDown(() {
    header.dispose();
    status.dispose();
  });

  ChatHeaderAction action(String id, List<String> log) => ChatHeaderAction(
    id: id,
    label: id,
    icon: const Icon(Icons.copy_rounded),
    onPressed: () => log.add(id),
  );

  // No Material under the header, as over the chat: the text must carry the
  // chrome's own style, not inherit one.
  Future<void> pump(
    WidgetTester tester, {
    String title = 'Design review',
    String? subtitle = '24 members',
    Future<bool> Function()? onBack,
    bool backInChat = true,
    VoidCallback? onSearch,
    bool searchOpen = false,
    List<ChromeMenuEntry> menu = const [],
    int selectionCount = 0,
    List<ChatHeaderAction> selectionActions = const [],
    double textScale = 1,
    Size size = const Size(400, 800),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    header
      ..setSearchOpen(open: searchOpen)
      ..setSelection(selectionCount, actions: selectionActions);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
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
                    controller: header,
                    title: title,
                    subtitle: subtitle,
                    status: status,
                    chat: 'chat',
                    commands: onBack == null && onSearch == null
                        ? null
                        : _Commands(onBack, onSearch),
                    backInChat: backInChat,
                    searchField: onSearch == null && !searchOpen
                        ? null
                        : const SizedBox.expand(key: _fieldKey),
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

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  double opacityOf(WidgetTester tester, Finder finder) => tester
      .widgetList<Opacity>(
        find.ancestor(of: finder, matching: find.byType(Opacity)),
      )
      .fold(1, (value, opacity) => value * opacity.opacity);

  group('chat', () {
    testWidgets('shows the title with its subtitle in the chrome text', (
      tester,
    ) async {
      await pump(tester, onBack: () async => true, onSearch: () {});

      expect(find.text('Design review'), findsOneWidget);
      expect(find.text('24 members'), findsOneWidget);
      expect(find.byKey(ChatHeader.backKey), findsOneWidget);
      expect(find.byKey(ChatHeader.searchKey), findsOneWidget);
      expectChromeText(tester, within: find.byType(ChatHeader));
      final header = tester.getRect(find.byType(ChatHeader));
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

      status.value = ConnectionStatus.online;
      await tester.pumpAndSettle();
      expect(find.text('24 members'), findsOneWidget);
    });

    testWidgets('no back button without a back, no menu button without rows', (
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

    testWidgets('the menu grows out of the end pill; a row closes it and '
        'runs once', (tester) async {
      var chosen = 0;
      await pump(
        tester,
        onSearch: () {},
        menu: [
          ChromeMenuEntry.action(
            id: 'debug',
            icon: const Icon(Icons.bug_report_outlined),
            label: 'Debug tools',
            onSelected: () => chosen++,
          ),
        ],
      );
      final endPill = tester.getRect(
        find.ancestor(
          of: find.byKey(ChatHeader.menuKey),
          matching: find.byType(ChromeMenuAnchor),
        ),
      );

      await tester.tap(find.byKey(ChatHeader.menuKey));
      await settle(tester);
      expect(find.text('Debug tools'), findsOneWidget);
      expectChromeText(
        tester,
        within: find.byKey(ChromeMenuRow.keyOf('debug')),
      );
      final menu = tester.getRect(find.byType(GlassSurface).last);
      expect(menu.right, closeTo(endPill.right, 0.5));
      // 8 above the pill, but not past the screen's top.
      expect(menu.top, closeTo(endPill.top - 8 < 0 ? 0 : endPill.top - 8, 0.5));

      await tester.tap(find.byKey(ChromeMenuRow.keyOf('debug')));
      await tester.pump();
      await tester.tap(
        find.byKey(ChromeMenuRow.keyOf('debug')),
        warnIfMissed: false,
      );
      await settle(tester);

      expect(chosen, 1);
      expect(find.text('Debug tools'), findsNothing);
    });

    testWidgets('a burst of taps on the menu button opens one menu', (
      tester,
    ) async {
      await pump(
        tester,
        menu: [
          ChromeMenuEntry.action(
            id: 'settings',
            icon: const Icon(Icons.settings_outlined),
            label: 'Settings',
            onSelected: () {},
          ),
        ],
      );
      final button = tester.widget<GlassHeaderButton>(
        find.byKey(ChatHeader.menuKey),
      );

      for (var i = 0; i < 5; i++) {
        button.onPressed!();
      }
      await settle(tester);

      expect(find.byKey(ChromeMenuRow.keyOf('settings')), findsOneWidget);
    });

    testWidgets('a press held on the menu button opens it; sliding onto a '
        'row and lifting chooses the row', (tester) async {
      var chosen = 0;
      await pump(
        tester,
        menu: [
          ChromeMenuEntry.action(
            id: 'settings',
            icon: const Icon(Icons.settings_outlined),
            label: 'Settings',
            onSelected: () => chosen++,
          ),
        ],
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(ChatHeader.menuKey)),
      );
      await tester.pump(ChromeMenuTrigger.holdDuration);
      await settle(tester);
      await gesture.moveTo(
        tester.getCenter(find.byKey(ChromeMenuRow.keyOf('settings'))),
      );
      await tester.pump();
      await gesture.up();
      await settle(tester);

      expect(chosen, 1);
      expect(find.text('Settings'), findsNothing);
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
          ChromeMenuEntry.action(
            id: 'settings',
            icon: const Icon(Icons.settings_outlined),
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
  });

  testWidgets('the title takes all the room between the back and the end '
      'pill, whatever its length', (tester) async {
    await pump(
      tester,
      title: 'Al',
      subtitle: 'x',
      onBack: () async => true,
      onSearch: () {},
      menu: [ChromeMenuEntry.action(id: 'a', label: 'A', onSelected: () {})],
    );
    final row = tester.getRect(
      find.ancestor(of: find.text('Al'), matching: find.byType(Row)).first,
    );
    final back = tester.getRect(find.byKey(ChatHeader.backKey));
    final search = tester.getRect(find.byKey(ChatHeader.searchKey));
    // The row ends its end inset (16) before the end pill's gap (6).
    expect(row.left, greaterThan(back.right));
    expect(row.right, closeTo(search.left - 6 - 16, 8));
  });

  group('search', () {
    testWidgets('opening widens the middle pill over the bar as the title and '
        'the end pill fade, and the field fades in', (tester) async {
      await pump(
        tester,
        onBack: () async => true,
        onSearch: () {},
        menu: [ChromeMenuEntry.action(id: 'a', label: 'A', onSelected: () {})],
      );
      expect(find.byKey(_fieldKey), findsNothing);

      await pump(
        tester,
        onBack: () async => true,
        onSearch: () {},
        searchOpen: true,
        menu: [ChromeMenuEntry.action(id: 'a', label: 'A', onSelected: () {})],
      );
      // 80 ms into the 150 ms field fade and the 320 ms widening.
      await tester.pump(const Duration(milliseconds: 80));
      final midField = opacityOf(tester, find.byKey(_fieldKey));
      expect(midField, inExclusiveRange(0, 1));
      await settle(tester);

      expect(opacityOf(tester, find.byKey(_fieldKey)), 1);
      expect(opacityOf(tester, find.text('Design review')), 0);
      final field = tester.getRect(find.byKey(_fieldKey));
      // From after the back pill (6 + 46 + 6) and 16 in, to the bar's end
      // less its edge: the end pill has gone.
      expect(field.left, closeTo(58 + 16, 0.5));
      expect(field.right, closeTo(400 - 6, 0.5));
    });

    testWidgets("the back reads as closing the search, and the chat's "
        'buttons are gone', (tester) async {
      var searches = 0;
      await pump(
        tester,
        onBack: () async => false,
        onSearch: () => searches++,
        searchOpen: true,
      );
      await settle(tester);

      expect(
        tester.getSemantics(find.byKey(ChatHeader.backKey)).label,
        'Close search',
      );
      // The chat's buttons have faded out of the end pill.
      expect(find.byKey(ChatHeader.searchKey), findsNothing);
      expect(searches, 0);
    });

    testWidgets('a header without a back in the chat shows one in the search', (
      tester,
    ) async {
      await pump(tester, onBack: () async => false, backInChat: false);
      final back = find.byKey(ChatHeader.backKey);
      expect(back, findsNothing);

      await pump(
        tester,
        onBack: () async => false,
        backInChat: false,
        searchOpen: true,
      );
      await settle(tester);
      expect(
        tester
            .widget<GlassSurface>(
              find
                  .ancestor(of: back, matching: find.byType(GlassSurface))
                  .first,
            )
            .opacity,
        1,
      );
    });
  });

  group('selection', () {
    testWidgets('the count and the actions fade in as the title goes; the '
        'end pill fits the actions', (tester) async {
      final log = <String>[];
      await pump(tester, onBack: () async => false, onSearch: () {});
      await pump(
        tester,
        onBack: () async => false,
        onSearch: () {},
        selectionCount: 3,
        selectionActions: [action('copy', log), action('delete', log)],
      );
      await tester.pump(const Duration(milliseconds: 100));
      final count = find.byKey(ChatHeader.countKey);
      expect(opacityOf(tester, count), inExclusiveRange(0, 1));
      await settle(tester);

      expect(opacityOf(tester, count), 1);
      expect(tester.getSemantics(count).label, '3 messages');
      expect(opacityOf(tester, find.text('Design review')), 0);
      expect(
        tester.getSemantics(find.byKey(ChatHeader.backKey)).label,
        'Clear selection',
      );
      final pill = tester.getRect(
        find
            .ancestor(
              of: find.byKey(ChatHeader.actionKey('copy')),
              matching: find.byType(GlassSurface),
            )
            .first,
      );
      expect(pill.width, closeTo(38 * 2 + 8, 0.5));
      expectChromeText(tester, within: find.byType(ChatHeader));

      await tester.tap(find.byKey(ChatHeader.actionKey('copy')));
      expect(log, ['copy']);
    });

    testWidgets('the back arrow turns into the X and back', (tester) async {
      await pump(tester, onBack: () async => false);
      final glyph = find.descendant(
        of: find.byKey(ChatHeader.backKey),
        matching: find.byType(AnimatedChromeGlyph<ChromeBackGlyphState>),
      );
      AnimatedChromeGlyph<ChromeBackGlyphState> morph() =>
          tester.widget<AnimatedChromeGlyph<ChromeBackGlyphState>>(glyph);
      expect(morph().state, ChromeBackGlyphState.back);
      expect(morph().glyph.motion, ChatHeaderMotion.backMorph);

      await pump(
        tester,
        onBack: () async => false,
        selectionCount: 1,
        selectionActions: const [],
      );
      expect(morph().state, ChromeBackGlyphState.close);
      await settle(tester);
      // Settled, nothing ticks: the glyph's ticker stopped with the turn.
      expect(tester.binding.hasScheduledFrame, isFalse);

      await pump(tester, onBack: () async => false);
      expect(morph().state, ChromeBackGlyphState.back);
      await settle(tester);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('an action that goes fades out, then the others close up; '
        'one that comes waits for the room, then fades in', (tester) async {
      final log = <String>[];
      Future<void> select(List<String> ids, int count) => pump(
        tester,
        onBack: () async => false,
        selectionCount: count,
        selectionActions: [for (final id in ids) action(id, log)],
      );
      await select(['edit', 'copy', 'delete'], 1);
      await settle(tester);
      // The actions stand against the pill's end: those before a leaving
      // one move over it.
      final editAt = tester.getRect(find.byKey(ChatHeader.actionKey('edit')));

      await select(['edit', 'delete'], 2);
      await tester.pump(const Duration(milliseconds: 200));
      // Copy is fading in place; edit has not moved yet.
      final copy = find.byKey(ChatHeader.actionKey('copy'));
      expect(opacityOf(tester, copy), inExclusiveRange(0, 1));
      expect(
        tester.getRect(find.byKey(ChatHeader.actionKey('edit'))).left,
        closeTo(editAt.left, 0.5),
      );
      await settle(tester);
      expect(copy, findsNothing);
      expect(
        tester.getRect(find.byKey(ChatHeader.actionKey('edit'))).left,
        closeTo(editAt.left + 38, 0.5),
      );

      await select(['edit', 'copy', 'delete'], 1);
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacityOf(tester, copy), 0);
      await settle(tester);
      expect(opacityOf(tester, copy), 1);
      expect(
        tester.getRect(find.byKey(ChatHeader.actionKey('edit'))).left,
        closeTo(editAt.left, 0.5),
      );
    });

    testWidgets('the count rolls to the new number', (tester) async {
      await pump(
        tester,
        onBack: () async => false,
        selectionCount: 3,
        selectionActions: const [],
      );
      await settle(tester);

      await pump(
        tester,
        onBack: () async => false,
        selectionCount: 4,
        selectionActions: const [],
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.getSemantics(find.byKey(ChatHeader.countKey)).label,
        '4 messages',
      );
      await settle(tester);
    });

    testWidgets('leaving keeps the count and the actions while they fade', (
      tester,
    ) async {
      final log = <String>[];
      await pump(
        tester,
        onBack: () async => false,
        selectionCount: 2,
        selectionActions: [action('delete', log)],
      );
      await settle(tester);

      await pump(tester, onBack: () async => false);
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        tester.getSemantics(find.byKey(ChatHeader.countKey)).label,
        '2 messages',
      );
      expect(find.byKey(ChatHeader.actionKey('delete')), findsOneWidget);
      // A burst on a leaving action does nothing.
      for (var i = 0; i < 3; i++) {
        await tester.tap(
          find.byKey(ChatHeader.actionKey('delete')),
          warnIfMissed: false,
        );
      }
      expect(log, isEmpty);
      await settle(tester);
      expect(find.byKey(ChatHeader.countKey), findsNothing);
    });
  });

  testWidgets("the search field's clear X winds into a ring while a query "
      'runs, and back once the ring has come round', (tester) async {
    final scroll = ChatScrollController();
    addTearDown(scroll.dispose);
    final search = ChatSearchController(
      scroll: scroll,
      dataSource: GeneratedChatDataSource(messageCount: 1),
      // A query in flight from the start: the test holds it there.
      initialState: const ChatSearchState.searching(query: 'design'),
    );
    addTearDown(search.dispose);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ControllerScope<ChatSearchController>.value(
              search,
              child: const Center(
                child: SizedBox(
                  width: 300,
                  height: 48,
                  child: ChatSearchField(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byKey(ChatSearchField.fieldKey), 'design');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final glyph = find.byType(AnimatedChromeGlyph<ChromeCloseGlyphState>);
    ChromeCloseGlyphState state() =>
        tester.widget<AnimatedChromeGlyph<ChromeCloseGlyphState>>(glyph).state;
    expect(state(), ChromeCloseGlyphState.progress);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'it spins');

    search.close();
    await tester.pump();
    expect(state(), ChromeCloseGlyphState.close);
    // The ring comes round to the X within a cycle, then nothing ticks.
    await tester.pump(ChatSearchField.clearGlyph.cycle);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  test("the search panel's line: the active result counted from the newest, "
      'or none found', () {
    expect(
      ChatSearchPanel.lineOf(const ChatSearchState.idle(), TestL10n.en),
      '',
    );
    expect(
      ChatSearchPanel.lineOf(
        const ChatSearchState.searching(query: 'a'),
        TestL10n.en,
      ),
      '',
    );
    expect(
      ChatSearchPanel.lineOf(
        const ChatSearchState.populated(query: 'a', hits: [3, 8, 12], index: 2),
        TestL10n.en,
      ),
      '1 of 3',
    );
    expect(
      ChatSearchPanel.lineOf(
        const ChatSearchState.populated(query: 'a', hits: [3, 8, 12], index: 0),
        TestL10n.en,
      ),
      '3 of 3',
    );
    expect(
      ChatSearchPanel.lineOf(
        const ChatSearchState.empty(query: 'a'),
        TestL10n.en,
      ),
      'No results',
    );
  });
}
