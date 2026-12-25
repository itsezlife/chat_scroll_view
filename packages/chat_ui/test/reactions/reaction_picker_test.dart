/// The full reaction picker over an open message menu.
///
/// **Seam:** [ChatMessageMenu.show] with a [ReactionPicker] as its picker,
/// observed through what is on screen, the menu's result and the callbacks.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart' show FakeAssetProducer;
import 'package:panel_catalog/panel_catalog.dart';
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_shell/panel_shell.dart';

import 'reaction_support.dart';

final _set = pickerReactions;

// The packs' first row: two rows of the first reactions, a title and a row of
// the rest, a title.
const double _cats = 91.5 + 2 * 36.25 + 30 + 36.25 + 30 + 18;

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
    ReactionSet? set,
    ValueListenable<double>? keyboard,
    ReactionStyle style = const ReactionStyle(),
    int packSize = 1,
    bool byPull = false,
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
    set: set,
    keyboard: keyboard,
    style: style,
    packSize: packSize,
    byPull: byPull,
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
    final strip = tester
        .widget<ReactionPicker>(find.byType(ReactionPicker))
        .session
        .origin
        .strip;
    // The tabs (36), the field's row (52), 3.5 over the rows.
    expect(first.top + 91.5 + 36.25 / 2, slots.values.first.center.dy);
    expect(first.left, strip.left + 2);
  });

  testWidgets("the strip's pictures are out of their cells until they are "
      'there', (tester) async {
    await open(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 200));
    expect(leaf(tester, _set.first).mark, CatalogLeafMark.away);
    expect(leaf(tester, _set[7]).mark, CatalogLeafMark.none);
    expect(find.byType(ReactionStripPicture), findsNWidgets(7));
    await tester.pumpAndSettle();
    expect(leaf(tester, _set.first).mark, CatalogLeafMark.none);
    expect(find.byType(ReactionStripPicture), findsNothing);
  });

  testWidgets('a press chooses once, with where the picture was', (
    tester,
  ) async {
    await open(tester);
    final at =
        surface(tester).topLeft + const Offset(5 + 36.25 * 1.5, 91.5 + 18);
    await tester.tapAt(at);
    await tester.tapAt(at + const Offset(36, 0));
    await tester.pumpAndSettle();
    final result = results.single! as ChatMessageMenuReactionResult;
    expect(result.reaction, _set[1]);
    expect(result.picture!.size, const Size(30.75, 30.75));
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

  testWidgets('opened by a pull it gives the strip back at rest: the control '
      'comes back as its disc, on every frame', (tester) async {
    await open(tester, byPull: true);
    // What the control paints: the disc through the picker's scale.
    double discHeight(Finder of) => tester
        .getRect(find.descendant(of: of, matching: find.byType(DecoratedBox)))
        .height;
    final travelling = find.descendant(
      of: find.byType(ReactionPicker),
      matching: expandControl,
    );
    await tester.tapAt(const Offset(5, 795));
    await tester.pump();
    var before = 0.0;
    var frames = 0;
    while (find.byType(ReactionPicker).evaluate().isNotEmpty) {
      if (travelling.evaluate().isNotEmpty) {
        final now = discHeight(travelling);
        expect(now, inInclusiveRange(before, 30));
        before = now;
        frames++;
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(frames, greaterThan(15));
    expect(before, greaterThan(29));
    expect(discHeight(expandControl), 30);
    expect(
      tester.getSize(find.byType(ChatMessageMenuReactions)),
      const Size(304, 48),
    );
  });

  testWidgets('a custom emoji the user may not choose is locked, says so once '
      'in a burst and leaves it open', (tester) async {
    await open(tester, customAvailable: false);
    expect(leaf(tester, custom).mark, CatalogLeafMark.locked);
    // Two rows of the first, the title and a row of the rest, the title.
    final at = surface(tester).topLeft + const Offset(23, _cats);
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
    await tester.tapAt(surface(tester).topLeft + const Offset(23, _cats));
    await tester.pumpAndSettle();
    expect(denied, isEmpty);
    expect((results.single! as ChatMessageMenuReactionResult).reaction, custom);
  });

  testWidgets(
    'a folded pack is three rows, the last cell for the rest: a burst of '
    'presses on it opens the pack once and chooses nothing',
    (tester) async {
      await open(
        tester,
        packSize: 30,
        screen: const Size(400, 900),
        style: const ReactionStyle(
          mobilePicker: ReactionPickerLayout$Mobile(packRows: 3),
        ),
      );
      List<CatalogLeaf> cats() => tester
          .widget<PanelCatalogViewport>(viewport)
          .snapshots
          .value
          .sections
          .last
          .leaves;
      expect(cats(), hasLength(24));
      expect(cats().last.more, 7);
      expect(cats().last.semanticLabel, '+7');
      // The last cell of the pack's third row, once the page is at its end.
      await tester.drag(viewport, const Offset(0, -400));
      await tester.pumpAndSettle();
      // 38 under the last row.
      final at =
          surface(tester).bottomLeft + const Offset(5 + 36.25 * 7.5, -38 - 18);
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      expect(cats(), hasLength(30));
      expect(cats().where((leaf) => leaf.more != null), isEmpty);
      expect(results, isEmpty);
    },
  );

  testWidgets("a pack is all there, and so is a pointer's", (tester) async {
    await open(tester, packSize: 90);
    expect(leaves(tester).where((leaf) => leaf.more != null), isEmpty);
    expect(
      leaves(tester).where((leaf) => leaf.key.toString().contains('cat ')),
      hasLength(89),
    );
    await tester.pumpWidget(const SizedBox());
    await open(
      tester,
      packSize: 90,
      presentation: ChatMessageMenuPresentation.popup,
      screen: const Size(800, 800),
    );
    expect(leaves(tester).where((leaf) => leaf.more != null), isEmpty);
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
    expect(surface(tester).height, 3 * 36.25 + 8);
  });

  testWidgets('rises over the keyboard', (tester) async {
    await open(tester, message: const Rect.fromLTWH(40, 420, 200, 48));
    tester.view.viewInsets = const FakeViewPadding(bottom: 350);
    await tester.pumpAndSettle();
    expect(surface(tester).bottom, lessThanOrEqualTo(800 - 350 - 16));
  });

  testWidgets('right to left it starts at the right', (tester) async {
    await open(tester, direction: TextDirection.rtl);
    await tester.tapAt(surface(tester).topRight + const Offset(-23, 90 + 18));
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

  testWidgets(
    'on the way in it draws its frame: the pictures on their way, the '
    'page whole, its rows and tabs coming in from the first',
    (tester) async {
      await open(tester, settle: false);
      final slots = tester
          .widget<ReactionPicker>(find.byType(ReactionPicker))
          .session
          .origin
          .slots;
      CatalogLeafScale cells() =>
          tester.widget<PanelCatalogViewport>(viewport).leafScale!;
      double row(int row) =>
          cells().scaleAt(Rect.fromLTWH(5, 91.5 + 36.25 * row, 36.25, 36.25));
      double tabs() => tester
          .widget<EmojiCategoryStrip>(find.byType(EmojiCategoryStrip))
          .tabScale!
          .value;
      // The strip waits 50 ms.
      expect([row(0), row(1), tabs()], [0, 0, 0]);
      // 100 ms into 450: 0.597 of the way.
      await tester.pump(const Duration(milliseconds: 150));
      const p = 0.597;
      final first = tester.getCenter(find.byType(ReactionStripPicture).first);
      final slot = slots.values.first.center;
      expect(first.dx, moreOrLessEquals(slot.dx - .875 * p, epsilon: .1));
      expect(first.dy, moreOrLessEquals(slot.dy, epsilon: .1));
      expect(row(1), inExclusiveRange(0.7, 0.85));
      expect(row(3), inExclusiveRange(0, row(1)));
      expect(row(5), 0);
      expect(
        find.ancestor(
          of: viewport,
          matching: find.byWidgetPredicate(
            (widget) => widget is Opacity && widget.opacity < 1,
          ),
        ),
        findsNothing,
      );
      await tester.pumpAndSettle();
      expect([row(0), row(5), tabs()], [1, 1, 1]);
    },
  );

  testWidgets('on the way out the page fades as a whole and no row shrinks', (
    tester,
  ) async {
    await open(tester);
    await tester.tapAt(const Offset(5, 795));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    expect(
      find.ancestor(
        of: viewport,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Opacity && widget.opacity > .2 && widget.opacity < .8,
        ),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<PanelCatalogViewport>(viewport)
          .leafScale!
          .scaleAt(const Rect.fromLTWH(5, 260, 36, 36)),
      1,
    );
    await tester.pumpAndSettle();
    expect(find.byType(ReactionPicker), findsNothing);
  });

  testWidgets('scrolled down it closes from where it is: the grid neither '
      'jumps nor moves, and fades', (tester) async {
    await open(tester, packSize: 90);
    await tester.drag(viewport, const Offset(0, -260));
    await tester.pumpAndSettle();
    double offset() =>
        tester.widget<PanelCatalogViewport>(viewport).controller.offset;
    final scrolled = offset();
    expect(scrolled, greaterThan(200));
    final box = surface(tester);

    await tester.tapAt(const Offset(5, 795));
    await tester.pump();
    expect(offset(), scrolled);
    expect(surface(tester), box);
    // Whole on the first frame.
    expect(
      find.ancestor(
        of: viewport,
        matching: find.byWidgetPredicate(
          (widget) => widget is Opacity && widget.opacity < 1,
        ),
      ),
      findsNothing,
    );
    var frames = 0;
    var before = 0.0;
    while (true) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.byType(ReactionPicker).evaluate().isEmpty) break;
      expect(offset(), scrolled);
      expect(surface(tester), box);
      final pictures = find.descendant(
        of: find.byType(ReactionPicker),
        matching: find.byType(ReactionStripPicture),
      );
      if (pictures.evaluate().isNotEmpty) {
        final now = tester
            .widget<Opacity>(
              find
                  .ancestor(of: pictures.first, matching: find.byType(Opacity))
                  .first,
            )
            .opacity;
        expect(now, greaterThanOrEqualTo(before));
        before = now;
      }
      frames++;
    }
    expect(frames, greaterThan(15));
    expect(before, greaterThan(.95));
  });

  testWidgets("a search's results stay as it closes into the strip", (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(EditableText), 'x');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 795));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    expect(leaves(tester).map((leaf) => leaf.tag), [_set[18]]);
    await tester.pumpAndSettle();
    expect(find.byType(ReactionPicker), findsNothing);
    expect(expandControl.hitTestable(), findsOneWidget);
    expect(results, isEmpty);
  });

  testWidgets('a reaction of the strip that is in a pack too keeps its cell '
      'there as the picker closes', (tester) async {
    await openReactionPicker(
      tester,
      reactions: [custom, ..._set],
      producer: FakeAssetProducer(),
    );
    await tester.tapAt(const Offset(5, 795));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      [
        for (final leaf in leaves(tester))
          if (leaf.tag == custom) leaf.mark,
      ],
      [CatalogLeafMark.away, CatalogLeafMark.none],
    );
    await tester.pumpAndSettle();
  });

  testWidgets('every cell of the set plays what the set plays, in each '
      'section and in a search', (tester) async {
    ContentKey idleOf(Reaction reaction) =>
        ContentKey.document('idle ${reaction.key}');
    await open(
      tester,
      set: FakeReactionSet(
        _set,
        content: {
          for (final reaction in _set)
            (reaction, ReactionRole.idle): idleOf(reaction),
        },
      ),
    );
    bool plays(CatalogLeaf leaf) => switch (leaf.tag) {
      final Reaction$Emoji reaction =>
        leaf.animated && leaf.key == idleOf(reaction),
      _ => true,
    };
    expect(leaves(tester).where((leaf) => !plays(leaf)), isEmpty);
    expect(leaves(tester).length, _set.length + 1);
    await tester.enterText(find.byType(EditableText), 'x');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(leaves(tester).single.tag, _set[18]);
    expect(plays(leaves(tester).single), isTrue);
  });

  group('the tabs', () {
    final strip = find.byType(EmojiCategoryStrip);

    testWidgets('are one for the reactions and one for each pack, and a press '
        'goes to it', (tester) async {
      await open(tester, screen: const Size(400, 360));
      final top = surface(tester).topLeft;
      expect(tester.getRect(strip), top & const Size(300, 36));
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Recently used'), findsOneWidget);
      expect(find.bySemanticsLabel('Cats'), findsWidgets);
      semantics.dispose();
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(top + const Offset(5 + 33 + 15, 18));
      }
      await tester.pumpAndSettle();
      // The strip stays; what is under it has moved.
      expect(tester.getRect(strip), top & const Size(300, 36));
      expect(
        tester.getTopLeft(find.byType(PanelSearchField)).dy,
        lessThan(top.dy + 36),
      );
      expect(results, isEmpty);
    });

    testWidgets('are not there over a list of the chat', (tester) async {
      await open(tester, flat: true);
      expect(strip, findsNothing);
    });
  });

  testWidgets('a search changes what is in it and nothing of its size, and '
      'has no title', (tester) async {
    await open(tester);
    final box = surface(tester);
    final browsed = titles(tester);
    final field = find.byType(EditableText);
    await tester.tap(field);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(field, 'x');
    await tester.pump(const Duration(milliseconds: 400));
    // Nothing has come yet: what was there still is.
    expect(titles(tester), browsed);
    expect(surface(tester).size, box.size);

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(titles(tester), ['']);
    expect(surface(tester), box);
    expect(tester.getTopLeft(find.byType(PanelSearchField)), box.topLeft);

    await tester.enterText(field, 'zz');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('No reactions found'), findsOneWidget);
    expectChromeText(tester, within: find.byType(ReactionPicker));
    expect(surface(tester), box);

    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(titles(tester), browsed);
    expect(find.text('No reactions found'), findsNothing);
    expect(surface(tester), box);
  });

  testWidgets('goes with a keyboard the host tells of, on the same frame and '
      'as large as it was', (tester) async {
    final keyboard = ValueNotifier<double>(0);
    addTearDown(keyboard.dispose);
    await open(
      tester,
      keyboard: keyboard,
      message: const Rect.fromLTWH(40, 420, 200, 48),
    );
    final box = surface(tester);
    for (final height in [100.0, 200.0, 350.0]) {
      keyboard.value = height;
      await tester.pump();
      final bottom = 800 - height - 16;
      expect(surface(tester).bottom, bottom < box.bottom ? bottom : box.bottom);
      expect(surface(tester).size, box.size);
    }
    keyboard.value = 0;
    await tester.pump();
    expect(surface(tester), box);
  });

  testWidgets("its measures and its strip's are the host's, in the one "
      'style of the reactions', (tester) async {
    await open(
      tester,
      style: const ReactionStyle(
        mobilePicker: ReactionPickerLayout$Mobile(
          strip: ChatMessageMenuStripLayout$Sheet(slot: Size(36, 44)),
          extent: 280,
          columns: 7,
          beforeStrip: 0,
        ),
      ),
    );
    final strip = tester
        .widget<ReactionPicker>(find.byType(ReactionPicker))
        .session
        .origin
        .strip;
    expect(strip.height, 44);
    expect(surface(tester).size, const Size(280, 280));
    expect(surface(tester).left, strip.left);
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
