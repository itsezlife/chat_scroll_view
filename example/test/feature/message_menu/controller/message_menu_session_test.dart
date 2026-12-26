import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_reactions_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_action_id.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_catalog.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_media.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_pointer_row.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_row.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_strip_enter.dart';
import 'package:chat_ui/chat_ui.dart'
    show MessageMenuContent, MessageMenuEntry, MessageMenuPolicy;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart' show MediaItemAction;

import '../../../support/chat_actions_fake.dart';
import '../../../support/chat_reactions_host_fake.dart';
import '../../../support/menu_surfaces.dart';
import '../../../support/test_l10n.dart';

class _OneMessageSource extends ChatDataSource {
  _OneMessageSource({String content = 'hello'}) {
    upsertMessages(<IChatMessage>[
      ChatMessage$User(
        id: 1,
        sender: 'User',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        content: content,
      ),
    ]);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

ChatMessageMenuRequest _request({
  required int messageId,
  ChatMessageMenuPointState pointState = ChatMessageMenuPointState.inside,
  ChatMessageMenuMembership membership = ChatMessageMenuMembership.idle,
  bool hasTextSelection = false,
  bool overlapsTextSelection = false,
  String? selectedTextSnapshot,
  List<int>? selectUpToIds,
  ChatInlineHit? inlineHit,
}) => ChatMessageMenuRequest(
  // A secondary click opens the menu on every platform.
  gesture: ChatMessageMenuGesture.secondaryTap,
  messageId: messageId,
  slotGlobal: const Rect.fromLTWH(0, 0, 100, 40),
  tapGlobal: const Offset(10, 10),
  pointState: pointState,
  membership: membership,
  hasTextSelection: hasTextSelection || overlapsTextSelection,
  overlapsTextSelection: overlapsTextSelection,
  selectedTextSnapshot: selectedTextSnapshot,
  selectUpToIds: selectUpToIds,
  inlineHit: inlineHit,
);

const _tap = Offset(500, 300);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('present frames the request surface, clipped to the band', (
    tester,
  ) async {
    final dataSource = _OneMessageSource();
    final selection = ChatSelectionController(
      policy: const ChatSelectionPolicy.mobile(),
    );
    addTearDown(dataSource.dispose);
    addTearDown(selection.dispose);
    final menu = MessageMenuSession(
      dataSource: dataSource,
      selection: selection,
      actions: ChatActions$Fake(),
      onOutcome: (_) {},
      surfaces: MenuSurfaces(),
    );
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(18)),
    );
    const request = ChatMessageMenuRequest(
      // A secondary click opens the menu on every platform.
      gesture: ChatMessageMenuGesture.secondaryTap,
      messageId: 1,
      slotGlobal: Rect.fromLTWH(0, 100, 400, 80),
      tapGlobal: Offset(140, 130),
      surfaceGlobal: Rect.fromLTWH(40, 110, 200, 56),
      surfaceShape: shape,
      bandGlobal: Rect.fromLTRB(0, 60, 400, 500),
    );

    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => menu.present(context, request),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();

    final scrim = tester.widget<ChatMessageMenuScrim>(
      find.byType(ChatMessageMenuScrim),
    );
    expect(scrim.hole, request.surfaceGlobal);
    expect(scrim.holeShape, shape);
    expect(scrim.holeClip, request.bandGlobal);
  });

  group('the Edit row', () {
    // A long press opens the menu of the message under the finger; whether it
    // offers Edit is the host's rule for what the message is.
    Future<void> openMenu(WidgetTester tester, String content) async {
      final dataSource = _OneMessageSource(content: content);
      final selection = ChatSelectionController(
        policy: const ChatSelectionPolicy.mobile(),
      );
      addTearDown(dataSource.dispose);
      addTearDown(selection.dispose);
      final menu = MessageMenuSession(
        dataSource: dataSource,
        selection: selection,
        actions: ChatActions$Fake(
          editable: (id) => switch (dataSource.getMessage(id)) {
            final message? => MessageEditability.canEdit(
              message,
              chat: const ChatCapabilities(
                editing: EditingCapabilities.unrestricted,
              ),
              policy: MessageEditPolicy.android,
              now: DateTime(2026, 12, 24),
              isOwn: false,
              describe: BundledPacks.describe,
            ),
            null => false,
          },
        ),
        onOutcome: (_) {},
        surfaces: MenuSurfaces(),
      );
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () =>
                      menu.present(context, _request(messageId: 1)),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('is offered on a text message', (tester) async {
      await openMenu(tester, 'hello');

      expect(find.text('Edit'), findsOneWidget);
    });

    testWidgets('is not offered on a sticker or a GIF, the rest stays', (
      tester,
    ) async {
      for (final item in [
        VideoStickerPack.stickers.first,
        VideoStickerPack.gifs.first,
      ]) {
        await openMenu(tester, StickerMessageBody.of(item));

        expect(find.text('Edit'), findsNothing, reason: item.name);
        expect(find.text('Delete'), findsOneWidget, reason: item.name);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('the rows of the entries', () {
    const notInstalled = MessageMenuContent.sticker(
      key: ContentKey.document('s1'),
      pack: PackId('cats'),
      packInstalled: false,
      favourite: true,
    );
    const installed = MessageMenuContent.sticker(
      key: ContentKey.document('s1'),
      pack: PackId('cats'),
      packInstalled: true,
      favourite: true,
    );
    String label(
      MessageMenuEntry entry,
      MessageMenuPolicy policy, [
      MessageMenuContent? content,
    ]) => switch (MessageMenuCatalog.rowOf(
      entry,
      policy,
      l10n: TestL10n.en,
      content: content,
    )) {
      ChatMessageMenuAction(:final label) => label,
      _ => fail('no row for $entry'),
    };

    test('each platform labels the content rows as it does', () {
      const android = MessageMenuPolicy.android();
      const iOS = MessageMenuPolicy.iOS();
      const desktop = MessageMenuPolicy.desktop();
      const web = MessageMenuPolicy.web(touch: false);
      expect(label(MessageMenuEntry.viewPack, android), 'Add to Stickers');
      expect(label(MessageMenuEntry.viewPack, iOS), 'View Pack');
      expect(
        label(MessageMenuEntry.viewPack, desktop, installed),
        'View sticker set',
      );
      expect(
        label(MessageMenuEntry.viewPack, desktop, notInstalled),
        'Add stickers',
      );
      expect(
        label(MessageMenuEntry.removeFavourite, android),
        'Delete from Favorites',
      );
      expect(
        label(MessageMenuEntry.removeFavourite, iOS),
        'Remove from Favorites',
      );
      expect(label(MessageMenuEntry.saveGif, android), 'Save to GIFs');
      expect(label(MessageMenuEntry.saveGif, desktop), 'Save GIF');
      expect(label(MessageMenuEntry.saveGif, web), 'Save to GIFs');
    });

    test('Cancel sending reads as each platform says it', () {
      expect(
        label(
          MessageMenuEntry.cancelSending,
          const MessageMenuPolicy.android(),
        ),
        'Cancel sending',
      );
      expect(
        label(
          MessageMenuEntry.cancelSendingItem,
          const MessageMenuPolicy.iOS(),
        ),
        'Cancel Sending',
      );
      expect(
        label(
          MessageMenuEntry.cancelSending,
          const MessageMenuPolicy.desktop(),
        ),
        'Cancel upload',
      );
    });

    test("the bulk entries keep the single rows' ids, with their own "
        'labels', () {
      const desktop = MessageMenuPolicy.desktop();
      for (final (entry, id, text) in [
        (
          MessageMenuEntry.copySelectedMessages,
          MessageMenuActionId.copy,
          'Copy Selected as Text',
        ),
        (
          MessageMenuEntry.forwardSelected,
          MessageMenuActionId.forward,
          'Forward Selected',
        ),
        (
          MessageMenuEntry.deleteSelected,
          MessageMenuActionId.delete,
          'Delete Selected',
        ),
      ]) {
        expect(MessageMenuCatalog.idOf(entry), id);
        expect(label(entry, desktop), text);
      }
      expect(
        MessageMenuCatalog.rowOf(
          MessageMenuEntry.media,
          desktop,
          l10n: TestL10n.en,
        ),
        isNull,
      );
    });

    test('every row shows a glyph of the chrome icon font', () {
      for (final policy in const [
        MessageMenuPolicy.android(),
        MessageMenuPolicy.iOS(),
        MessageMenuPolicy.desktop(),
        MessageMenuPolicy.web(touch: false),
      ]) {
        for (final entry in MessageMenuEntry.values) {
          switch (MessageMenuCatalog.rowOf(
            entry,
            policy,
            l10n: TestL10n.en,
            content: installed,
          )) {
            case ChatMessageMenuAction(:final icon):
              expect(icon.fontFamily, 'Lucide', reason: '$entry on $policy');
              expect(icon.fontPackage, 'chrome_foundation');
            case _:
          }
        }
      }
      for (final row in MessageMenuMediaRows.rowsFor(
        MediaItemAction.values.toSet(),
        TestL10n.en,
      )) {
        switch (row) {
          case ChatMessageMenuAction(:final icon, :final id):
            expect(icon.fontFamily, 'Lucide', reason: id);
          case _:
            fail('a media row is an action');
        }
      }
    });
  });
  group('the Android message menu', () {
    // A long press at [tap] on a one-message chat, under the app's chrome
    // theme (tests run as Android).
    Future<void> open(
      WidgetTester tester, {
      Offset tap = _tap,
      bool settle = true,
    }) async {
      final dataSource = _OneMessageSource();
      final selection = ChatSelectionController(
        policy: const ChatSelectionPolicy.mobile(),
      );
      addTearDown(dataSource.dispose);
      addTearDown(selection.dispose);
      final menu = MessageMenuSession(
        dataSource: dataSource,
        selection: selection,
        actions: ChatActions$Fake(),
        onOutcome: (_) {},
        reactions: ChatReactionsHost$Fake.menu(),
        surfaces: MenuSurfaces(),
      );
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => menu.present(
                    context,
                    ChatMessageMenuRequest(
                      // A secondary click opens the menu on every platform.
                      gesture: ChatMessageMenuGesture.secondaryTap,
                      messageId: 1,
                      slotGlobal: Rect.fromLTWH(0, tap.dy - 30, 800, 80),
                      tapGlobal: tap,
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      if (settle) {
        await tester.pump(const Duration(seconds: 1));
      } else {
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    Rect cardRect(WidgetTester tester) =>
        tester.getRect(find.byType(ChatMessageMenuCard).first);

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }

    testWidgets('its card is the scrim menu glass, its rows the chrome\'s: '
        '48 tall, label 43 after the icon\'s start, 18 in', (tester) async {
      await open(tester);

      final card = find.byType(ChatMessageMenuCard).first;
      expect(
        find.descendant(
          of: card,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is GlassSurface && widget.material == GlassMaterial.menu,
          ),
        ),
        findsOneWidget,
      );
      final row = find.ancestor(
        of: find.text('Copy'),
        matching: find.byType(MessageMenuRow),
      );
      expect(tester.getSize(row).height, 48);
      expect(
        tester.getTopLeft(find.text('Copy')).dx - tester.getTopLeft(row).dx,
        18 + 43,
      );
      expect(tester.getSize(card).width, greaterThanOrEqualTo(200));
    });

    testWidgets('its rows draw label and icon in the text colour, the '
        'Delete row too', (tester) async {
      await open(tester);

      for (final label in ['Copy', 'Delete']) {
        final row = find
            .ancestor(
              of: find.text(label),
              matching: find.byType(MessageMenuRow),
            )
            .first;
        final icon = tester.widget<Icon>(
          find.descendant(of: row, matching: find.byType(Icon)),
        );
        expect(icon.color, const ChromePalette.dark().onSurface, reason: label);
        expect(
          tester.widget<Text>(find.text(label)).style?.color,
          const ChromePalette.dark().onSurface,
          reason: label,
        );
      }
    });

    testWidgets('its reaction strip comes in on its own: scaled up from its '
        'end, opening from it, over 250 ms', (tester) async {
      await open(tester, settle: false);

      final enter = find.byType(MessageMenuStripEnter);
      expect(enter, findsOneWidget);
      final scale = tester.widget<Transform>(
        find.descendant(of: enter, matching: find.byType(Transform)).first,
      );
      expect(scale.transform.storage[0], lessThan(1));
      expect(scale.alignment, const Alignment(0.75, 0));

      await tester.pump(const Duration(milliseconds: 300));
      // Whole and at rest: no scale but 1 anywhere in it.
      for (final transform in tester.widgetList<Transform>(
        find.descendant(of: enter, matching: find.byType(Transform)),
      )) {
        expect(transform.transform.storage[0], 1);
      }
      expect(
        tester.getSize(find.byType(ChatMessageMenuReactions)),
        tester.getSize(enter),
      );
    });

    testWidgets('its reaction strip is the same glass', (tester) async {
      await open(tester);

      final glass = find.byWidgetPredicate(
        (widget) =>
            widget is GlassSurface && widget.material == GlassMaterial.menu,
      );
      expect(
        find.ancestor(
          of: find.byType(ChatMessageMenuReactions),
          matching: glass,
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(ChatMessageMenuReactions),
          matching: glass,
        ),
        findsOneWidget,
      );
    });

    testWidgets('it pops from its bottom right corner, its rows never '
        'scaling apart from the card, and its card starts 24 in from its strip, '
        'which ends 24 left of the press', (tester) async {
      await open(tester);

      final appear = tester.widget<ChromeAppear>(find.byType(ChromeAppear));
      expect(appear.motion, const AppearMotion.zoom());
      expect(appear.origin, Alignment.bottomRight);
      expect(find.byType(AppearContent), findsNothing);
      final card = tester.getRect(find.byType(ChatMessageMenuCard).first);
      final strip = tester.getRect(find.byType(ChatMessageMenuReactions));
      expect(strip.right, closeTo(_tap.dx - 24, 0.01));
      expect(card.left, closeTo(strip.left + 24, 0.01));
    });

    for (final (name, at) in <(String, Offset Function(Rect card))>[
      ('left of it', (card) => card.centerLeft - const Offset(8, 0)),
      ('at the screen edge', (card) => Offset(2, card.center.dy)),
      ('right of it', (card) => card.centerRight + const Offset(8, 0)),
    ]) {
      testWidgets('a press $name dismisses it', (tester) async {
        await open(tester);
        expect(find.text('Copy'), findsOneWidget);

        await tester.tapAt(at(cardRect(tester)));
        await settle(tester);
        expect(find.text('Copy'), findsNothing);
      });
    }
  });

  testWidgets('a second secondary click where the menu was opened closes it '
      '(desktop)', (tester) async {
    final dataSource = _OneMessageSource();
    final selection = ChatSelectionController(
      policy: const ChatSelectionPolicy.desktop(),
    );
    addTearDown(dataSource.dispose);
    addTearDown(selection.dispose);
    final menu = MessageMenuSession(
      dataSource: dataSource,
      selection: selection,
      actions: ChatActions$Fake(),
      onOutcome: (_) {},

      policy: (_) => const MessageMenuPolicy.desktop(),
      // The card alone at the pointer: no reaction row above it.
      reactions: MessageMenuReactions(
        binding: const MessageReactionsBinding(),
        recents: () => const [],
      ),
      surfaces: MenuSurfaces(),
    );
    const click = Offset(300, 200);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => menu.present(
                  context,
                  const ChatMessageMenuRequest(
                    // A secondary click opens the menu on every platform.
                    gesture: ChatMessageMenuGesture.secondaryTap,
                    messageId: 1,
                    slotGlobal: Rect.fromLTWH(0, 170, 800, 60),
                    tapGlobal: click,
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Select'), findsOneWidget);

    // The menu grows from the pointer: the second click lands on its edge.
    await tester.tapAt(click + const Offset(4, 4), buttons: kSecondaryButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Select'), findsNothing);
    expect(menu.isPresenting, isFalse);
  });

  testWidgets(
    'the desktop menu of a sent message carries the reaction row on the '
    'bubble, and none beside it',
    (tester) async {
      final dataSource = _OneMessageSource();
      final selection = ChatSelectionController(
        policy: const ChatSelectionPolicy.desktop(),
      );
      addTearDown(dataSource.dispose);
      addTearDown(selection.dispose);
      final menu = MessageMenuSession(
        dataSource: dataSource,
        selection: selection,
        actions: ChatActions$Fake(),
        onOutcome: (_) {},
        reactions: ChatReactionsHost$Fake.menu(),
        surfaces: MenuSurfaces(),
      );
      Future<void> openAt(ChatMessageMenuPointState pointState) async {
        await tester.pumpWidget(
          ChromeThemeScope(
            palette: const ChromePalette.dark(),
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => menu.present(
                      context,
                      ChatMessageMenuRequest(
                        // A secondary click opens the menu on every platform.
                        gesture: ChatMessageMenuGesture.secondaryTap,
                        messageId: 1,
                        slotGlobal: const Rect.fromLTWH(0, 170, 800, 60),
                        tapGlobal: const Offset(300, 200),
                        pointState: pointState,
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      await openAt(ChatMessageMenuPointState.inside);
      expect(find.text('Reply'), findsOneWidget);
      expect(find.byType(ChatMessageMenuReactions), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      await openAt(ChatMessageMenuPointState.outside);
      expect(find.text('Select'), findsOneWidget);
      expect(find.text('Reply'), findsNothing);
      expect(find.byType(ChatMessageMenuReactions), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'the desktop menu is the pointer menu with icons: its rows, card and '
    'motion, growing from the corner at the pointer',
    (tester) async {
      final dataSource = _OneMessageSource();
      final selection = ChatSelectionController(
        policy: const ChatSelectionPolicy.desktop(),
      );
      addTearDown(dataSource.dispose);
      addTearDown(selection.dispose);
      final menu = MessageMenuSession(
        dataSource: dataSource,
        selection: selection,
        actions: ChatActions$Fake(),
        onOutcome: (_) {},

        // The card alone at the pointer: no reaction row above it.
        reactions: MessageMenuReactions(
          binding: const MessageReactionsBinding(),
          recents: () => const [],
        ),
        surfaces: MenuSurfaces(),
      );
      const click = Offset(300, 200);
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.dark(),
          pointerMenu: PointerMenuTokens.night,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => menu.present(
                    context,
                    const ChatMessageMenuRequest(
                      // A secondary click opens the menu on every platform.
                      gesture: ChatMessageMenuGesture.secondaryTap,
                      messageId: 1,
                      slotGlobal: Rect.fromLTWH(0, 170, 800, 60),
                      tapGlobal: click,
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final row = find
          .ancestor(
            of: find.text('Select'),
            matching: find.byType(MessageMenuPointerRow),
          )
          .first;
      final label = tester.getRect(find.text('Select'));
      final rowRect = tester.getRect(row);
      // The label 54 in, 8 above and below it.
      expect(label.left - rowRect.left, 54);
      expect(label.top - rowRect.top, 8);
      expect(rowRect.bottom - label.bottom, 8);
      final text = tester.widget<Text>(find.text('Select'));
      expect(text.style?.color, PointerMenuTokens.night.text);
      expect(text.style?.fontSize, 13);
      // The icon, 24, 15 in and 5 down, in the menu's bold colour.
      final icon = find.descendant(of: row, matching: find.byType(Icon));
      expect(tester.getTopLeft(icon) - rowRect.topLeft, const Offset(15, 5));
      expect(tester.widget<Icon>(icon).size, 24);
      expect(tester.widget<Icon>(icon).color, PointerMenuTokens.night.arrow);
      final appear = tester.widget<ChromeAppear>(find.byType(ChromeAppear));
      expect(appear.motion, const AppearMotion.grow());
      expect(appear.origin, Alignment.topLeft);
      final card = tester.getRect(find.byType(ChatMessageMenuCard));
      expect(card.topLeft, click + const Offset(5, 0));
      // The padding above the first row of a menu with icons.
      expect(
        tester.getTopLeft(find.byType(MessageMenuPointerRow).first).dy -
            card.top,
        5,
      );
      // As wide as its widest row, 156 at least.
      expect(card.width, greaterThanOrEqualTo(156));
      expect(
        find.descendant(
          of: find.byType(ChatMessageMenuCard),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ColoredBox &&
                widget.color == PointerMenuTokens.night.background,
          ),
        ),
        findsOneWidget,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'a hovered desktop row keeps its label: the over fill is painted under '
    'it, in the over text colour',
    (tester) async {
      final dataSource = _OneMessageSource();
      final selection = ChatSelectionController(
        policy: const ChatSelectionPolicy.desktop(),
      );
      addTearDown(dataSource.dispose);
      addTearDown(selection.dispose);
      final menu = MessageMenuSession(
        dataSource: dataSource,
        selection: selection,
        actions: ChatActions$Fake(),
        onOutcome: (_) {},
        surfaces: MenuSurfaces(),
      );
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.dark(),
          pointerMenu: PointerMenuTokens.night,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => menu.present(
                    context,
                    const ChatMessageMenuRequest(
                      // A secondary click opens the menu on every platform.
                      gesture: ChatMessageMenuGesture.secondaryTap,
                      messageId: 1,
                      slotGlobal: Rect.fromLTWH(0, 170, 800, 60),
                      tapGlobal: Offset(300, 200),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Select')));
      await tester.pump();

      const over = PointerMenuTokens.night;
      final label = tester.widget<Text>(find.text('Select'));
      expect(label.style?.color, over.textOver);
      expect(label.style?.color, isNot(over.backgroundOver));
      final row = find
          .ancestor(
            of: find.text('Select'),
            matching: find.byType(MessageMenuPointerRow),
          )
          .first;
      expect(
        tester.renderObject(row),
        paints
          ..something(
            (method, arguments) =>
                method == #drawPaint &&
                // A paint keeps its colour in single precision.
                (arguments.single as Paint).color.toARGB32() ==
                    over.backgroundOver.toARGB32(),
          )
          ..paragraph(),
        reason: 'the fill first, then the label over it',
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
