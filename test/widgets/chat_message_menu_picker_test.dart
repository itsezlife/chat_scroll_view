/// The menu's strip that expands, and the session of the picker it grows
/// into.
///
/// **Seam:** [ChatMessageMenu.show] with a `pickerBuilder`, and
/// [ChatMessageMenuReactions] alone, observed through what is on screen, what
/// the picker is told and the menu's result.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _set = [
  for (var i = 0; i < 24; i++) Reaction.emoji(String.fromCharCode(0x1F600 + i)),
];

const _controlKey = ValueKey('control');

Finder get _expand => find.byKey(_controlKey);

Widget _expandControl(BuildContext context, ChatMessageMenuExpandSlot slot) =>
    GestureDetector(
      key: _controlKey,
      behavior: HitTestBehavior.opaque,
      onTap: slot.onExpand,
      child: slot.framed(
        color: const Color(0xFF888888),
        icon: const SizedBox.square(dimension: 24),
      ),
    );

Finder _emoji(int i) => find.text(String.fromCharCode(0x1F600 + i));

void main() {
  tearDown(ChatPreImeBackBinding.debugReset);

  test("a phone's pull: 0.6 of the finger up to its way of 42, a twentieth "
      'past it, all of it back', () {
    const pull = ChatMessageMenuStripPull();
    expect(pull.after(0, 35), closeTo(0.5, 1e-9));
    expect(pull.after(0, 70), closeTo(1, 1e-9));
    expect(pull.after(1.1, 42), closeTo(1.15, 1e-9));
    expect(pull.after(1.95, 420), 2);
    expect(pull.after(1, -21), 0.5);
    expect(pull.after(0.2, -42), 0);
    expect(pull.opens(0.95), isFalse);
    expect(pull.opens(0.96), isTrue);
    expect(pull.grownBy(1), 6);
    expect(pull.nextScale(0.4), 0.4);
    expect(pull.nextScale(1.4), 1);
  });

  group('the strip that expands', () {
    late int expanded;
    late ChatMessageMenuStripSlots? slots;

    Future<void> pump(
      WidgetTester tester, {
      List<Reaction>? reactions,
      ChatMessageMenuStripLayout layout = ChatMessageMenuStripLayout.sheet,
      Set<Reaction> chosen = const {},
      bool expands = true,
      double? width,
      double screen = 400,
      TextDirection direction = TextDirection.ltr,
    }) async {
      expanded = 0;
      slots = null;
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(screen, 600);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: Center(
              child: SizedBox(
                width: width,
                child: ChatMessageMenuReactions(
                  reactions: reactions ?? _set,
                  layout: layout,
                  chosen: chosen,
                  onReaction: (_, _) {},
                  expandBuilder: _expandControl,
                  onExpand: expands
                      ? (value) {
                          expanded++;
                          slots = value;
                        }
                      : null,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('a phone shows seven and the control; the rest wait in the '
        'picker', (tester) async {
      await pump(tester);

      expect(_emoji(6), findsOneWidget);
      expect(_emoji(7), findsNothing);
      expect(_expand, findsOneWidget);
      // Eight slots of 36, 8 in at either end.
      expect(
        tester.getSize(find.byType(ChatMessageMenuReactions)),
        const Size(304, 48),
      );
    });

    testWidgets('a narrow phone shows as many as it has room for', (
      tester,
    ) async {
      await pump(tester, screen: 200);
      // (200 - 36) / 34 is four.
      expect(_emoji(3), findsOneWidget);
      expect(_emoji(4), findsNothing);
      expect(_expand, findsOneWidget);
    });

    testWidgets('one that does not expand scrolls to all of them', (
      tester,
    ) async {
      await pump(tester, expands: false);
      expect(_expand, findsNothing);
      await tester.drag(_emoji(3), const Offset(-900, 0));
      await tester.pumpAndSettle();
      expect(_emoji(23), findsOneWidget);
    });

    testWidgets("a pointer's fills its width: as many as fit, the last slot "
        'the control', (tester) async {
      await pump(
        tester,
        layout: ChatMessageMenuStripLayout.popup,
        width: 14 + 32 * 9,
      );
      expect(_emoji(7), findsOneWidget);
      expect(_emoji(8), findsNothing);
      expect(_expand, findsOneWidget);
    });

    testWidgets('the control says where the strip and its slots are, once in '
        'a burst', (tester) async {
      await pump(tester);
      final strip = tester.getRect(find.byType(ChatMessageMenuReactions));

      await tester.tap(_expand);
      await tester.tap(_expand);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(_expand);

      expect(expanded, 1);
      expect(slots!.strip, strip);
      expect(slots!.slots.keys, _set.take(7));
      expect(
        slots!.slots[_set.first],
        Rect.fromLTWH(strip.left + 8, strip.top, 36, 48),
      );
      expect(
        slots!.control!.slot,
        Rect.fromLTWH(strip.left + 260, strip.top, 36, 48),
      );
      expect(slots!.atRest, same(slots));
      await tester.pump(const Duration(milliseconds: 300));
    });

    group('pulled to its start', () {
      late List<String> haptics;

      setUp(() => haptics = []);

      Future<TestGesture> hold(WidgetTester tester) async {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add('${call.arguments}');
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
        return tester.startGesture(tester.getCenter(_emoji(4)));
      }

      testWidgets('the next reaction comes out, and a lift past the way '
          'opens the picker', (tester) async {
        await pump(tester);
        final gesture = await hold(tester);
        await gesture.moveBy(const Offset(-kTouchSlop - 1, 0));
        await gesture.moveBy(const Offset(-35, 0));
        await tester.pump();
        expect(_emoji(7), findsOneWidget, reason: 'half way: the next one');
        expect(haptics, isEmpty);

        await gesture.moveBy(const Offset(-40, 0));
        await tester.pump();
        expect(haptics, hasLength(1));

        await gesture.up();
        await tester.pump();
        expect(expanded, 1);
        await tester.pump(const Duration(milliseconds: 300));
      });

      testWidgets('its slots make room, the next comes out between the last '
          'and the control, and the strip grows', (tester) async {
        await pump(tester);
        final rest = tester.getRect(find.byType(ChatMessageMenuReactions));
        Rect disc() => tester.getRect(
          find.descendant(of: _expand, matching: find.byType(DecoratedBox)),
        );
        Rect material() => tester.getRect(
          find
              .descendant(
                of: find.byType(ChatMessageMenuReactions),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(disc().size, const Size.square(30));
        final gesture = await hold(tester);
        await gesture.moveBy(const Offset(-kTouchSlop - 1, 0));
        // 70 of the finger is 42 of the strip: 1.
        await gesture.moveBy(const Offset(-70, 0));
        await tester.pump();

        expect(_emoji(0).evaluate(), isNotEmpty);
        expect(tester.getCenter(_emoji(0)).dx, closeTo(rest.left + 24.7, 0.5));
        // The seventh from 224 by 224 / 286 of 46; the eighth from 250 by
        // 258 / 284 of 34; the control stays.
        expect(
          tester.getCenter(_emoji(6)).dx,
          closeTo(rest.left + 205.97, 0.5),
        );
        expect(
          tester.getCenter(_emoji(7)).dx,
          closeTo(rest.left + 219.11 + 18, 0.5),
        );
        for (final i in [0, 3, 6, 7]) {
          expect(
            tester.getCenter(_emoji(i)).dy,
            closeTo(rest.center.dy, 0.5),
            reason: 'one line, in the middle of a strip that grew',
          );
        }
        expect(disc().center, Offset(rest.left + 278, rest.center.dy));
        expect(disc().size, const Size(30, 42));
        expect(material(), rest.inflate(6).intersect(material()));
        expect(material().height, 60);
        expect(tester.getRect(find.byType(ChatMessageMenuReactions)), rest);

        await gesture.up();
        await tester.pump();
        final held = slots!;
        expect(held.strip.height, 60);
        expect(held.slots.keys, _set.take(8));
        expect(held.slots[_set[6]]!.left, closeTo(rest.left + 187.97, 0.5));
        expect(held.control!.pull, 1);
        expect(held.atRest.control!.pull, 0);
        expect(held.atRest.strip, rest);
        expect(held.atRest.slots.keys, _set.take(7));
        expect(
          held.atRest.slots[_set[6]]!.left,
          closeTo(rest.left + 224, 0.01),
        );
        await tester.pump(const Duration(milliseconds: 300));
      });

      testWidgets('a lift short of it lets the strip back', (tester) async {
        await pump(tester);
        final gesture = await hold(tester);
        await gesture.moveBy(const Offset(-kTouchSlop - 1, 0));
        await gesture.moveBy(const Offset(-35, 0));
        await gesture.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump();
        expect(expanded, 0);
        expect(_emoji(7), findsNothing);
      });

      testWidgets('is pulled the other way right to left', (tester) async {
        await pump(tester, direction: TextDirection.rtl);
        final gesture = await hold(tester);
        await gesture.moveBy(const Offset(kTouchSlop + 1, 0));
        await gesture.moveBy(const Offset(80, 0));
        await gesture.up();
        await tester.pump();
        expect(expanded, 1);
        await tester.pump(const Duration(milliseconds: 300));
      });
    });

    testWidgets("a phone marks the user's own; a pointer's does not", (
      tester,
    ) async {
      double heightOf(int i) => tester.getRect(_emoji(i)).height;

      await pump(tester, chosen: {_set[1]});
      expect(heightOf(1), closeTo(heightOf(0) * 0.76, 0.01));

      await pump(
        tester,
        layout: ChatMessageMenuStripLayout.popup,
        chosen: {_set[1]},
        width: 302,
      );
      expect(heightOf(1), heightOf(0));
    });

    testWidgets("a phone's slots come in one after another, and take a press "
        'before they have', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: ChatMessageMenuReactions(
              reactions: _set,
              onReaction: (_, _) => expanded++,
              expandBuilder: _expandControl,
              onExpand: (_) {},
            ),
          ),
        ),
      );
      double heightOf(int i) => tester.getRect(_emoji(i)).height;
      expanded = 0;
      await tester.pump(const Duration(milliseconds: 60));
      // The nearest to four fifths of the strip leads.
      expect(heightOf(6), greaterThan(0));
      expect(heightOf(0), 0);
      await tester.tapAt(
        tester.getTopLeft(find.byType(ChatMessageMenuReactions)) +
            const Offset(20, 24),
      );
      expect(expanded, 1);
      await tester.pump(const Duration(milliseconds: 300));
      expect(heightOf(0), heightOf(6));
    });
  });

  group('the picker', () {
    late List<ChatMessageMenuResult?> results;
    ChatMessageMenuPicker? picker;
    var backs = 0;

    Future<void> open(
      WidgetTester tester, {
      ChatMessageMenuPresentation presentation =
          ChatMessageMenuPresentation.sheet,
      bool Function()? onBack,
      Widget Function(BuildContext context, Widget session)? rootBuilder,
      ChatMessageMenuStripLayout? stripLayout,
      ChatMessageMenuSurfaceBuilder? surfaceBuilder,
      bool expand = true,
    }) async {
      results = [];
      picker = null;
      backs = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => results.add(
                await ChatMessageMenu.show(
                  context: context,
                  messageRect: const Rect.fromLTWH(40, 200, 200, 48),
                  tapGlobal: const Offset(500, 240),
                  presentation: presentation,
                  reactions: _set,
                  rootBuilder: rootBuilder,
                  stripLayout: stripLayout,
                  surfaceBuilder: surfaceBuilder,
                  items: const [
                    ChatMessageMenuItem(
                      id: 'edit',
                      label: 'Edit',
                      icon: Icons.edit,
                    ),
                  ],
                  expandBuilder: _expandControl,
                  pickerBuilder: (context, session) => _Picker(
                    session,
                    onMade: () {
                      picker = session;
                      if (onBack != null) session.answerBack(onBack);
                      backs++;
                    },
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      if (!expand) return;
      await tester.tap(_expand);
      await tester.pump();
    }

    final strip = find.byType(ChatMessageMenuReactions);
    final card = find.byType(ChatMessageMenuActionList);

    testWidgets('the strip is 10 above the card, which stands in from the '
        "menu's start by a quarter of what the strip leaves it", (
      tester,
    ) async {
      await open(tester, expand: false);
      final over = tester.getRect(strip);
      final under = tester.getRect(card);
      expect(over.size, const Size(304, 48));
      expect(under.width, 200);
      expect(under.top - over.bottom, 10);
      // The menu's box, 320 wide, ends 20 before the press: the strip 4
      // before that, the card 24 and (320 - 200) / 4 from its start.
      expect(over.right, 500 - 20 - 4);
      expect(under.left, 500 - 20 - 320 + 24 + 30);
    });

    testWidgets('what is under a strip that is pulled goes down with its '
        'edge', (tester) async {
      await open(tester, expand: false);
      final rest = tester.getRect(card);
      final gesture = await tester.startGesture(tester.getCenter(_emoji(4)));
      await gesture.moveBy(const Offset(-kTouchSlop - 1, 0));
      await gesture.moveBy(const Offset(-35, 0));
      await tester.pump();
      expect(tester.getRect(card).top - rest.top, closeTo(3, 0.01));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(card), rest);
      expect(picker, isNull);
    });

    testWidgets('a strip pulled open is not pulled once the picker is gone', (
      tester,
    ) async {
      await open(tester, expand: false);
      double pull() => tester
          .widget<ValueListenableBuilder<double>>(
            find.descendant(
              of: _expand,
              matching: find.byType(ValueListenableBuilder<double>),
            ),
          )
          .valueListenable
          .value;
      final gesture = await tester.startGesture(tester.getCenter(_emoji(4)));
      await gesture.moveBy(const Offset(-kTouchSlop - 1, 0));
      await gesture.moveBy(const Offset(-80, 0));
      expect(pull(), greaterThan(1));
      await gesture.up();
      await tester.pump();
      expect(picker!.origin.control!.pull, greaterThan(1));

      picker!.entered();
      await tester.pump(const Duration(milliseconds: 300));
      picker!
        ..close()
        ..hidden();
      await tester.pump();
      expect(pull(), 0);
      await tester.pumpAndSettle();
    });

    testWidgets("a host's own measures are the strip's and the menu's", (
      tester,
    ) async {
      await open(
        tester,
        stripLayout: const ChatMessageMenuStripLayout$Sheet(
          slot: Size(40, 52),
          gap: 14,
          mostShown: 5,
        ),
      );
      final over = tester.getRect(strip);
      expect(over.size, const Size(256, 52));
      expect(tester.getRect(card).top - over.bottom, 14);
    });

    testWidgets("the host's root is around the menu and the picker", (
      tester,
    ) async {
      const root = ValueKey('root');
      await open(
        tester,
        rootBuilder: (_, session) => KeyedSubtree(key: root, child: session),
      );
      expect(
        find.descendant(of: find.byKey(root), matching: find.text('Edit')),
        findsOneWidget,
      );
      await tester.tap(_expand);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byKey(root), matching: find.byType(_Picker)),
        findsOneWidget,
      );
    });

    testWidgets('takes the place of the strip, over the menu', (tester) async {
      await open(tester);
      expect(find.text('picker'), findsOneWidget);
      expect(picker!.origin.slots, hasLength(7));
      expect(_emoji(0).hitTestable(), findsNothing);
      expect(find.text('Edit').hitTestable(), findsNothing);
      expect(backs, 1, reason: 'one picker');
    });

    testWidgets("the menu under a phone's fades as the picker comes, a host's "
        'surface by itself: nothing over it is let through', (tester) async {
      double? card;
      final faded = find.ancestor(
        of: find.text('Edit'),
        matching: find.byWidgetPredicate(
          (widget) => widget is Opacity && widget.opacity < 1,
        ),
      );
      await open(tester);
      picker!.progress.value = 0.25;
      await tester.pump();
      expect(tester.widget<Opacity>(faded).opacity, 0.75);

      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        surfaceBuilder: (context, surface, child) => ValueListenableBuilder(
          valueListenable: surface.shown,
          child: child,
          builder: (context, shown, child) {
            if (surface is ChatMessageMenuSurface$Card) card = shown;
            return child!;
          },
        ),
      );
      expect(card, 1);
      for (final (progress, shown) in [(0.25, 0.75), (1.02, 0.0)]) {
        picker!.progress.value = progress;
        await tester.pump();
        expect(card, shown);
        expect(faded, findsNothing);
      }
      picker!
        ..entered()
        ..close()
        ..hidden();
      await tester.pump();
      expect(card, 1);
    });

    testWidgets('a choice is the result of the menu, with where it was and '
        'how it was found', (tester) async {
      await open(tester);
      picker!.entered();
      picker!.choose(
        _set[20],
        const Rect.fromLTWH(10, 20, 34, 34),
        source: PickSource.search,
      );
      await tester.pump();
      expect(
        results.single,
        ChatMessageMenuResult.reaction(
          _set[20],
          slot: const Rect.fromLTWH(10, 20, 34, 34),
          picture: const Rect.fromLTWH(10, 20, 34, 34),
          source: PickSource.search,
        ),
      );
      expect(picker!.phase, ChatMessageMenuPickerPhase.withMenu);
      picker!.choose(_set[1], Rect.zero);
      picker!.hidden();
      await tester.pumpAndSettle();
      expect(results, hasLength(1));
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('on a phone a press outside goes back to the strip, once the '
        'picker is open', (tester) async {
      await open(tester);
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(
        picker!.phase,
        ChatMessageMenuPickerPhase.entering,
        reason: 'still opening',
      );

      picker!.entered();
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(picker!.phase, ChatMessageMenuPickerPhase.toStrip);
      picker!.hidden();
      await tester.pump();
      expect(find.text('picker'), findsNothing);
      expect(_emoji(0).hitTestable(), findsOneWidget);
      expect(results, isEmpty);
      // It opens again.
      await tester.pump(ChatMessageMenuReactions.guardWindow);
      await tester.tap(_expand);
      await tester.pump();
      expect(find.text('picker'), findsOneWidget);
    });

    testWidgets('under a pointer a press outside closes the menu', (
      tester,
    ) async {
      await open(tester, presentation: ChatMessageMenuPresentation.popup);
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(results, [null]);
      expect(picker!.phase, ChatMessageMenuPickerPhase.withMenu);
      picker!.hidden();
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('Back is its own first, then goes to the strip, then closes '
        'the menu', (tester) async {
      var searching = true;
      await open(
        tester,
        onBack: () {
          final was = searching;
          searching = false;
          return was;
        },
      );
      picker!.entered();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(searching, isFalse);
      expect(picker!.phase, ChatMessageMenuPickerPhase.open);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(picker!.phase, ChatMessageMenuPickerPhase.toStrip);
      picker!.hidden();
      await tester.pump();
      expect(results, isEmpty);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(results, [null]);
    });

    testWidgets('is told of the keyboard, which the menu under it is not', (
      tester,
    ) async {
      await open(tester);
      tester.view.viewInsets = FakeViewPadding(
        bottom: 300 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.reset);
      await tester.pump();
      expect(find.text('keyboard 300.0'), findsOneWidget);
    });
  });
}

class _Picker extends StatefulWidget {
  const _Picker(this.session, {required this.onMade});

  final ChatMessageMenuPicker session;
  final VoidCallback onMade;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  @override
  void initState() {
    super.initState();
    widget.onMade();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('picker'),
          Text('keyboard ${MediaQuery.viewInsetsOf(context).bottom}'),
        ],
      ),
    ),
  );
}
