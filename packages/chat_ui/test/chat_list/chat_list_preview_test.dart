/// The chat preview from the chat list: the avatar zone, the menu's rows
/// per summary and preset, the long press that previews or selects, the
/// card's menu (a row closes the card, then acts; the pin 100 ms later; a
/// burst acts once), the expand that moves the same screen into a route
/// (its state kept), the passive card in landscape (pull 60 opens, lift
/// closes), and the saved chat's avatar.
///
/// **Seam:** `ChatListView` with a `ChatListPreview` over the headless
/// chat list's fakes (`ChatListRig`), its screen a stateful stand-in;
/// gestures through the tester, read back through the widgets, the
/// actions and the expand the site hands out.
library;

import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

/// The chat's screen in the card: a counter, its button a control that
/// keeps its taps, and a report of its first frame.
class _Screen extends StatefulWidget {
  const _Screen(this.chat);

  final ChatSummary chat;

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  int count = 0;
  static final List<_ScreenState> created = [];

  @override
  void initState() {
    super.initState();
    created.add(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) HeldOpenScope.ready(context);
    });
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFFEEEEEE),
    child: Column(
      children: [
        Text('Screen of ${widget.chat.title}: $count'),
        Text(ChatPreviewScope.previewingOf(context) ? 'previewing' : 'full'),
        PeekKeepsTap(
          child: GestureDetector(
            onTap: () => setState(() => count++),
            child: const ColoredBox(
              color: Color(0xFF000000),
              child: SizedBox(width: 60, height: 40, child: Text('Down')),
            ),
          ),
        ),
      ],
    ),
  );
}

final class _Site {
  final actions = <(CachedChatId, ChatPreviewAction)>[];
  final expanded = <CachedChatId>[];
  final peeks = PeekController();

  /// Whether the list is there.
  final shown = ValueNotifier(true);
  late ChatListRig rig;

  ChatListPreview preview({ChatPreviewMenu menu = ChatPreviewMenu.$Android}) =>
      ChatListPreview(
        peeks: peeks,
        menu: menu,
        chat: (context, chat) => _Screen(chat),
        onAction: (context, chat, action) => actions.add((chat.chat, action)),
        onExpand: (chat, screen) async {
          expanded.add(chat.chat);
          await Navigator.of(_listContext!).push(
            PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
              pageBuilder: (_, _, _) => screen,
            ),
          );
        },
      );
}

// The list's context, for the expand's navigator.
BuildContext? _listContext;

void main() {
  final strings = ChromeStringsPresets.english.chatList.actions;

  group('the avatar zone', () {
    test('the leading 60 of the row, mirrored right to left', () {
      for (final (x, direction, inside) in [
        (0.0, TextDirection.ltr, true),
        (59.9, TextDirection.ltr, true),
        (60.0, TextDirection.ltr, false),
        (390.0, TextDirection.ltr, false),
        (399.0, TextDirection.rtl, true),
        (340.0, TextDirection.rtl, true),
        (339.9, TextDirection.rtl, false),
        (10.0, TextDirection.rtl, false),
      ]) {
        expect(
          ChatPreviewHit.inAvatarZone(Offset(x, 30), 400, direction: direction),
          inside,
          reason: '$x ${direction.name}',
        );
      }
    });
  });

  group('the menu rows', () {
    bool saved(ChatSummary chat) => chat.chat == chatId(9);
    final policy = ChatListActionPolicy(isSaved: saved, pinLimit: 2);

    test('per summary and preset', () {
      for (final (menu, summary, pinned, rows) in [
        (
          ChatPreviewMenu.$Android,
          chat(1),
          0,
          [
            ChatPreviewAction.markUnread,
            ChatPreviewAction.pin,
            ChatPreviewAction.mute,
            ChatPreviewAction.delete,
          ],
        ),
        (
          ChatPreviewMenu.$Android,
          chat(1, unread: 3, pinned: 1, muted: true),
          2,
          [
            ChatPreviewAction.markRead,
            ChatPreviewAction.unpin,
            ChatPreviewAction.unmute,
            ChatPreviewAction.delete,
          ],
        ),
        (
          // The folder pins no more: no pin row.
          ChatPreviewMenu.$Android,
          chat(1, markedUnread: true),
          2,
          [
            ChatPreviewAction.markRead,
            ChatPreviewAction.mute,
            ChatPreviewAction.delete,
          ],
        ),
        (
          // The saved chat: no mute.
          ChatPreviewMenu.$Android,
          chat(9),
          0,
          [
            ChatPreviewAction.markUnread,
            ChatPreviewAction.pin,
            ChatPreviewAction.delete,
          ],
        ),
        (
          ChatPreviewMenu.$IOS,
          chat(1),
          0,
          [
            ChatPreviewAction.markUnread,
            ChatPreviewAction.archive,
            ChatPreviewAction.pin,
            ChatPreviewAction.mute,
            ChatPreviewAction.delete,
          ],
        ),
        (
          ChatPreviewMenu.$IOS,
          chat(1, folder: ChatFolder.archive),
          0,
          [
            ChatPreviewAction.markUnread,
            ChatPreviewAction.unarchive,
            ChatPreviewAction.pin,
            ChatPreviewAction.mute,
            ChatPreviewAction.delete,
          ],
        ),
        (
          // The saved chat is never archived, nor muted.
          ChatPreviewMenu.$IOS,
          chat(9),
          0,
          [
            ChatPreviewAction.markUnread,
            ChatPreviewAction.pin,
            ChatPreviewAction.delete,
          ],
        ),
      ]) {
        expect(
          menu.actionsOf(summary, pinned: pinned, policy: policy),
          rows,
          reason: '${summary.chat} pinned $pinned',
        );
      }
    });
  });

  group('from the list', () {
    late _Site site;

    Future<ChatListRig> pump(
      WidgetTester tester, {
      List<ChatSummary>? chats,
      Size window = const Size(400, 800),
      TextDirection direction = TextDirection.ltr,
      ChatListActionPolicy policy = const ChatListActionPolicy(),
      OpenLog? log,
    }) async {
      tester.view
        ..physicalSize = window
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      _ScreenState.created.clear();
      site = _Site();
      addTearDown(site.peeks.dispose);
      final rig = site.rig = await ChatListRig.create(
        cached: chats ?? [chat(1), chat(2, ago: 2, unread: 2)],
        onOpen: (log ?? OpenLog()).open,
      );
      addTearDown(rig.dispose);
      unawaited(rig.data.load());
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: ChromeStringsScope(
              strings: ChromeStringsPresets.english,
              child: child!,
            ),
          ),
          home: ChromeTextRoot(
            child: Directionality(
              textDirection: direction,
              child: Builder(
                builder: (context) {
                  _listContext = context;
                  return ValueListenableBuilder(
                    valueListenable: site.shown,
                    builder: (context, shown, list) =>
                        shown ? list! : const SizedBox.shrink(),
                    child: ChatListView(
                      dataSource: rig.data,
                      controller: rig.controller,
                      now: () => chatListNow,
                      preview: site.preview(),
                      actionPolicy: policy,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return rig;
    }

    Offset avatarOf(WidgetTester tester, int n, {bool rtl = false}) {
      final row = tester.getRect(find.byKey(ValueKey<Object>(chatId(n))));
      return Offset(rtl ? row.right - 30 : row.left + 30, row.center.dy);
    }

    // Holds a press at [at] past the hold and lets the card open.
    Future<TestGesture> hold(WidgetTester tester, Offset at) async {
      final gesture = await tester.startGesture(at);
      await tester.pump(PeekTiming.rowHold);
      await tester.pump(const Duration(milliseconds: 1));
      // The screen's first frame, then the open.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      return gesture;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    testWidgets('over a list that selects, a back closes the card alone; the '
        'next ends the selection', (tester) async {
      final rig = await pump(tester);
      final gesture = await hold(tester, avatarOf(tester, 1));
      await gesture.up();
      await settle(tester);
      rig.controller.hold(chat(2));
      await tester.pump();
      expect(rig.controller.selecting, isTrue);

      await tester.binding.handlePopRoute();
      expect(site.peeks.isOpen.value, isFalse);
      expect(rig.controller.selecting, isTrue);
      // In a row: the card is still on its way out.
      await tester.binding.handlePopRoute();
      expect(rig.controller.selecting, isFalse);
      await settle(tester);
      expect(find.text('Screen of Chat 1: 0'), findsNothing);
    });

    testWidgets('a long press on the avatar shows the chat in a card with '
        'its menu; the lift keeps it; nothing is selected', (tester) async {
      final rig = await pump(tester);
      final gesture = await hold(tester, avatarOf(tester, 1));

      expect(find.text('Screen of Chat 1: 0'), findsOneWidget);
      expect(find.text('previewing'), findsOneWidget);
      expect(rig.controller.selecting, isFalse);
      await gesture.up();
      await tester.pump();
      expect(site.peeks.isOpen.value, isTrue);
      for (final label in [
        strings.markAsUnread,
        strings.pin,
        strings.mute,
        strings.delete,
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expectChromeText(tester);
    });

    testWidgets('the rows go under a held finger: the card stays, as if the '
        'finger had lifted', (tester) async {
      await pump(tester);
      final gesture = await hold(tester, avatarOf(tester, 1));

      site.shown.value = false;
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Screen of Chat 1: 0'), findsOneWidget);
      expect(site.peeks.isOpen.value, isTrue);
      await tester.pump();
      expect(find.text(strings.delete), findsOneWidget);
      await gesture.up();
      await settle(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a long press past the avatar selects, with no card', (
      tester,
    ) async {
      final rig = await pump(tester);
      final row = tester.getRect(find.byKey(ValueKey<Object>(chatId(1))));
      final gesture = await hold(tester, Offset(row.left + 61, row.center.dy));
      await gesture.up();
      await tester.pump();
      expect(rig.controller.selected, {chatId(1)});
      expect(find.text('Screen of Chat 1: 0'), findsNothing);
      expect(site.peeks.isOpen.value, isFalse);

      // While selecting, the avatar selects too.
      final second = await hold(tester, avatarOf(tester, 2));
      await second.up();
      await tester.pump();
      expect(rig.controller.selected, {chatId(1), chatId(2)});
      expect(find.text('Screen of Chat 2: 0'), findsNothing);
    });

    testWidgets('right to left, the zone is the trailing 60', (tester) async {
      final rig = await pump(tester, direction: TextDirection.rtl);
      final gesture = await hold(tester, avatarOf(tester, 1, rtl: true));
      await gesture.up();
      await tester.pump();
      expect(find.text('Screen of Chat 1: 0'), findsOneWidget);
      expect(rig.controller.selecting, isFalse);
    });

    testWidgets('a row that goes with the finger still down lifts the card: '
        'it stays, and a tap outside closes it', (tester) async {
      await pump(tester);
      final gesture = await hold(tester, avatarOf(tester, 1));
      site.shown.value = false;
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 16));
      expect(site.peeks.isOpen.value, isTrue);
      expect(find.text('Screen of Chat 1: 0'), findsOneWidget);

      await gesture.up();
      await tester.pump();
      await tester.tapAt(const Offset(2, 798));
      await settle(tester);
      expect(site.peeks.isOpen.value, isFalse);
    });

    testWidgets('a row closes the card, then acts; a burst acts once', (
      tester,
    ) async {
      await pump(tester);
      final gesture = await hold(tester, avatarOf(tester, 2));
      await gesture.up();
      await tester.pump();

      await tester.tap(find.text(strings.markAsRead));
      await tester.tap(find.text(strings.markAsRead), warnIfMissed: false);
      await tester.tap(find.text(strings.mute), warnIfMissed: false);
      expect(site.actions, [(chatId(2), ChatPreviewAction.markRead)]);
      expect(site.peeks.isOpen.value, isFalse);
      await settle(tester);
      expect(find.text('Screen of Chat 2: 0'), findsNothing);
      expect(site.actions, hasLength(1));
    });

    testWidgets('the pin acts 100 ms after the card started to go', (
      tester,
    ) async {
      await pump(tester);
      final gesture = await hold(tester, avatarOf(tester, 1));
      await gesture.up();
      await tester.pump();

      await tester.tap(find.text(strings.pin));
      await tester.pump(const Duration(milliseconds: 99));
      expect(site.actions, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(site.actions, [(chatId(1), ChatPreviewAction.pin)]);
      await settle(tester);
    });

    testWidgets('its controls keep their taps; a tap on the card opens the '
        'same screen fully, under the open guard', (tester) async {
      final log = OpenLog();
      final rig = await pump(tester, log: log);
      final gesture = await hold(tester, avatarOf(tester, 1));
      await gesture.up();
      await tester.pump();
      final state = _ScreenState.created.single;

      await tester.tap(find.text('Down'));
      await tester.pump();
      expect(find.text('Screen of Chat 1: 1'), findsOneWidget);
      expect(site.expanded, isEmpty, reason: 'the control kept the tap');

      final opens = <ChatSummary>[];
      rig.controller.addOpenListener(opens.add);
      await tester.tap(find.text('Screen of Chat 1: 1'));
      await tester.pump();
      // The card fills the window and bounces, then hands the screen over.
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(site.expanded, [chatId(1)]);
      expect(opens.map((chat) => chat.chat), [chatId(1)]);
      expect(log.opened, isEmpty, reason: 'not a second open');
      expect(rig.controller.opening, isTrue, reason: 'the open in flight');
      expect(site.peeks.isOpen.value, isFalse);

      // The spike: the same state, moved, not a second screen.
      expect(_ScreenState.created, [same(state)]);
      expect(tester.state(find.byType(_Screen)), same(state));
      expect(find.text('Screen of Chat 1: 1'), findsOneWidget);
      expect(find.text('full'), findsOneWidget);
      expect(
        ModalRoute.of(tester.element(find.byType(_Screen)))?.isCurrent,
        isTrue,
      );

      // Back returns to the list; the open is over.
      Navigator.of(tester.element(find.byType(_Screen))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(_Screen), findsNothing);
      expect(rig.controller.opening, isFalse);
    });

    testWidgets('in landscape the card is passive: no menu, a pull of 60 '
        'opens it fully, felt', (tester) async {
      final feel = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            feel.add('${call.arguments}');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pump(tester, window: const Size(800, 400));
      final gesture = await hold(tester, avatarOf(tester, 1));
      expect(find.text('Screen of Chat 1: 0'), findsOneWidget);
      expect(find.text(strings.pin), findsNothing);
      expect(find.byType(ChromeMenuBody), findsNothing);
      feel.clear();

      for (var i = 0; i < 4; i++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      expect(feel, contains('HapticFeedbackType.selectionClick'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(site.expanded, [chatId(1)]);
      expect(find.text('full'), findsOneWidget);
    });

    testWidgets('in landscape the lift closes it', (tester) async {
      await pump(tester, window: const Size(800, 400));
      final gesture = await hold(tester, avatarOf(tester, 1));
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(site.peeks.isOpen.value, isFalse);
      await settle(tester);
      expect(find.byType(_Screen), findsNothing);
      expect(site.expanded, isEmpty);
    });

    testWidgets('the screen turns full as the expand starts, under the '
        'bounce', (tester) async {
      await pump(tester);
      final gesture = await hold(tester, avatarOf(tester, 1));
      await gesture.up();
      await tester.pump();
      await tester.tap(find.text('Screen of Chat 1: 0'));
      await tester.pump();
      expect(site.expanded, isEmpty, reason: 'still bouncing in the card');
      expect(find.text('full'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(site.expanded, [chatId(1)]);
      expect(find.text('full'), findsOneWidget);
    });

    group('felt', () {
      late List<String> feel;

      void listen(WidgetTester tester) {
        feel = [];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method.startsWith('HapticFeedback.')) {
              feel.add(call.method);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
      }

      testWidgets('a long press that selects is felt once; a tap that '
          'toggles is not; a long press while selecting toggles, felt', (
        tester,
      ) async {
        final rig = await pump(tester);
        listen(tester);
        final row = tester.getRect(find.byKey(ValueKey<Object>(chatId(1))));
        final first = await hold(tester, Offset(row.left + 100, row.center.dy));
        await first.up();
        await tester.pump();
        expect(rig.controller.selected, {chatId(1)});
        expect(feel, ['HapticFeedback.vibrate']);

        await tester.tap(find.byKey(ValueKey<Object>(chatId(2))));
        await tester.pump();
        expect(rig.controller.selected, {chatId(1), chatId(2)});
        expect(feel, hasLength(1), reason: 'a tap is not felt');

        final again = await hold(tester, Offset(row.left + 100, row.center.dy));
        await again.up();
        await tester.pump();
        expect(rig.controller.selected, {chatId(2)});
        expect(feel, ['HapticFeedback.vibrate', 'HapticFeedback.vibrate']);
      });

      testWidgets('a long press that previews is felt once, by the card', (
        tester,
      ) async {
        final rig = await pump(tester);
        listen(tester);
        final gesture = await hold(tester, avatarOf(tester, 1));
        await gesture.up();
        await tester.pump();
        expect(rig.controller.selecting, isFalse);
        expect(feel, ['HapticFeedback.vibrate']);
      });
    });
  });

  group('the saved chat', () {
    testWidgets('its row draws the bookmark on the saved gradient; others '
        'their initials', (tester) async {
      final rig = await ChatListRig.create(
        cached: [
          chat(1, title: 'Saved Messages'),
          chat(2, ago: 2),
        ],
      );
      addTearDown(rig.dispose);
      unawaited(rig.data.load());
      await tester.pumpWidget(
        chatListHost(
          ChatListView(
            dataSource: rig.data,
            controller: rig.controller,
            now: () => chatListNow,
            actionPolicy: ChatListActionPolicy(
              isSaved: (chat) => chat.chat == chatId(1),
            ),
            avatarBuilder: (context, chat, version, placeholder) =>
                const Text('picture'),
          ),
        ),
      );
      await tester.pump();

      final saved = find.byWidgetPredicate(
        (widget) => widget is ChromeIcon && widget.id == ChromeIconId.saved,
      );
      expect(saved, findsOneWidget);
      expect(
        tester.widget<ChromeIcon>(saved).size,
        ChatAvatar.rowSavedIconSize,
      );
      final avatar = tester.widget<ChatAvatar>(
        find.ancestor(of: saved, matching: find.byType(ChatAvatar)),
      );
      expect(avatar.saved, isTrue);
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byWidget(avatar),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final gradient =
          (box.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.colors, [
        ChatListTokens.defaultSavedAvatarTop,
        ChatListTokens.defaultSavedAvatarBottom,
      ]);
      // The host's picture stands in for every other chat.
      expect(find.text('picture'), findsOneWidget);
    });
  });
}
