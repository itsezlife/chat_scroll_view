/// The full reaction picker over an open message menu.
///
/// **Seam:** [ChatMessageMenu.show] with a [ReactionPicker] as its picker,
/// observed through what is on screen, the menu's result and the callbacks.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_catalog/panel_catalog.dart';
import 'package:panel_shell/panel_shell.dart';

import 'reaction_support.dart';

final _set = pickerReactions;

void main() {
  late List<ChatMessageMenuResult?> results;
  late List<ReactionDenial> denied;

  setUp(() {
    results = [];
    denied = [];
  });
  tearDown(ChatPreImeBackBinding.debugReset);

  Future<void> open(
    WidgetTester tester, {
    bool flat = false,
    List<ReactionCount> onMessage = const [],
    bool customAvailable = true,
    bool settle = true,
    ChatMessageMenuPresentation presentation =
        ChatMessageMenuPresentation.sheet,
    TextDirection direction = TextDirection.ltr,
    Size screen = const Size(400, 800),
    Rect message = const Rect.fromLTWH(40, 200, 200, 48),
  }) => openReactionPicker(
    tester,
    onResult: results.add,
    onDenied: denied.add,
    flat: flat,
    onMessage: onMessage,
    customAvailable: customAvailable,
    settle: settle,
    presentation: presentation,
    direction: direction,
    screen: screen,
    message: message,
  );

  final viewport = find.byType(PanelCatalogViewport);
  List<CatalogLeaf> leaves(WidgetTester tester) => [
    for (final section
        in tester
            .widget<PanelCatalogViewport>(viewport)
            .snapshots
            .value
            .sections)
      ...section.leaves,
  ];
  CatalogLeaf leaf(WidgetTester tester, Reaction reaction) =>
      leaves(tester).firstWhere((leaf) => leaf.tag == reaction);
  List<String?> titles(WidgetTester tester) => [
    for (final section
        in tester
            .widget<PanelCatalogViewport>(viewport)
            .snapshots
            .value
            .sections)
      section.title,
  ];
  // The picker as laid out open.
  Rect surface(WidgetTester tester) => tester.getRect(viewport);

  testWidgets('has the search field, the first reactions, the popular ones '
      'and the packs, in the chrome text', (tester) async {
    await open(tester);
    expect(titles(tester), ['', 'Popular', 'Cats']);
    expect(find.byType(PanelSearchField), findsOneWidget);
    expect(leaves(tester).first.tag, _set.first);
    expectChromeText(tester, within: find.byType(ReactionPicker));
  });

  testWidgets('its first cells stand where the strip had its slots', (
    tester,
  ) async {
    await open(tester, settle: false);
    final slots = tester
        .widget<ReactionPicker>(find.byType(ReactionPicker))
        .session
        .origin
        .slots;
    await tester.pumpAndSettle();
    final first = surface(tester);
    expect(first.size, const Size(300, 300));
    expect(first.top + 50 + 18, slots.values.first.center.dy);
    expect(
      first.left + 5 + 36.25 / 2,
      closeTo(slots.values.first.center.dx, 2),
    );
  });

  testWidgets("the strip's pictures are out of their cells until they are "
      'there', (tester) async {
    await open(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 200));
    expect(leaf(tester, _set.first).mark, CatalogLeafMark.away);
    expect(leaf(tester, _set[7]).mark, CatalogLeafMark.none);
    expect(find.byType(ReactionPicture), findsNWidgets(7));
    await tester.pumpAndSettle();
    expect(leaf(tester, _set.first).mark, CatalogLeafMark.none);
    expect(find.byType(ReactionPicture), findsNothing);
  });

  testWidgets('a press chooses once, with where the picture was', (
    tester,
  ) async {
    await open(tester);
    final at = surface(tester).topLeft + const Offset(5 + 36.25 * 1.5, 50 + 18);
    await tester.tapAt(at);
    await tester.tapAt(at + const Offset(36, 0));
    await tester.pumpAndSettle();
    final result = results.single! as ChatMessageMenuReactionResult;
    expect(result.reaction, _set[1]);
    expect(result.picture!.size, const Size(34, 34));
    expect((result.picture!.center - at).distance, lessThan(1));
    expect(result.source, PickSource.collection);
    expect(find.byType(ReactionPicker), findsNothing);
  });

  testWidgets('a search finds reactions of the set, and a pick says it was '
      'one; Back closes the search first', (tester) async {
    await open(tester);
    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'x');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(leaves(tester).map((leaf) => leaf.tag), [_set[18]]);

    await tester.tapAt(surface(tester).topLeft + const Offset(23, 68));
    await tester.pumpAndSettle();
    final result = results.single! as ChatMessageMenuReactionResult;
    expect(result.source, PickSource.search);
  });

  testWidgets('Back closes the search, then goes to the strip', (tester) async {
    await open(tester);
    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ReactionPicker), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ReactionPicker), findsNothing);
    expect(expandControl.hitTestable(), findsOneWidget);
    expect(results, isEmpty);
  });

  testWidgets('a press beside it goes to the strip', (tester) async {
    await open(tester);
    await tester.tapAt(const Offset(5, 795));
    await tester.pumpAndSettle();
    expect(find.byType(ReactionPicker), findsNothing);
    expect(results, isEmpty);
  });

  testWidgets('a custom emoji the user may not choose is locked, says so once '
      'in a burst and leaves it open', (tester) async {
    await open(tester, customAvailable: false);
    expect(leaf(tester, custom).mark, CatalogLeafMark.locked);
    // Two rows of the first, the title and a row of the rest, the title.
    final at =
        surface(tester).topLeft + const Offset(23, 50 + 72 + 66 + 30 + 18);
    await tester.tapAt(at);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(denied, [ReactionDenial.customUnavailable]);
    expect(results, isEmpty);
    expect(find.byType(ReactionPicker), findsOneWidget);
  });

  testWidgets('a custom emoji on the message is open to a user who may not '
      'choose others', (tester) async {
    await open(
      tester,
      customAvailable: false,
      onMessage: const [ReactionCount(custom, count: 1)],
    );
    expect(leaf(tester, custom).mark, CatalogLeafMark.none);
    await tester.tapAt(
      surface(tester).topLeft + const Offset(23, 50 + 72 + 66 + 30 + 18),
    );
    await tester.pumpAndSettle();
    expect(denied, isEmpty);
    expect((results.single! as ChatMessageMenuReactionResult).reaction, custom);
  });

  testWidgets("the user's own is marked", (tester) async {
    await open(
      tester,
      onMessage: [ReactionCount(_set[2], count: 1, chosenOrder: 0)],
    );
    expect(leaf(tester, _set[2]).mark, CatalogLeafMark.chosen);
  });

  testWidgets('a list of the chat is one grid as high as its rows, without a '
      'field or packs', (tester) async {
    await open(tester, flat: true);
    expect(titles(tester), ['']);
    expect(find.byType(PanelSearchField), findsNothing);
    expect(surface(tester).height, 3 * 36 + 8);
  });

  testWidgets('rises over the keyboard', (tester) async {
    await open(tester, message: const Rect.fromLTWH(40, 420, 200, 48));
    tester.view.viewInsets = const FakeViewPadding(bottom: 350);
    await tester.pumpAndSettle();
    expect(surface(tester).bottom, lessThanOrEqualTo(800 - 350 - 32));
  });

  testWidgets('right to left it starts at the right', (tester) async {
    await open(tester, direction: TextDirection.rtl);
    await tester.tapAt(surface(tester).topRight + const Offset(-23, 68));
    await tester.pumpAndSettle();
    expect(
      (results.single! as ChatMessageMenuReactionResult).reaction,
      _set.first,
    );
  });

  testWidgets("a pointer's is as wide as the strip and closes the menu by a "
      'press beside it', (tester) async {
    await open(
      tester,
      presentation: ChatMessageMenuPresentation.popup,
      screen: const Size(800, 800),
    );
    final session = tester
        .widget<ReactionPicker>(find.byType(ReactionPicker))
        .session;
    expect(surface(tester).width, session.origin.strip.width);
    expect(surface(tester).left, session.origin.strip.left);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(results, [null]);
    expect(find.byType(ReactionPicker), findsNothing);
  });

  testWidgets('without motion it is there at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester, settle: false);
    await tester.pump();
    expect(leaf(tester, _set.first).mark, CatalogLeafMark.none);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump();
    expect(find.byType(ReactionPicker), findsNothing);
  });
}
