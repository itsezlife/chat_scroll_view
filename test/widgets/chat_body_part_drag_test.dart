/// A body part's claim on a horizontal drag (`ChatBodyPartDrag`), against
/// the list's scroll, the long press and its span, the tap, the mouse's drag
/// selection and message selection.
///
/// **Seam:** a mounted [ChatScrollView] whose rows register a fake non-text
/// body with one part that claims; observed through what the claim hears, the
/// scroll position, the selected set, the interactions and the diagnostics.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chat_message.dart';

IChatMessage _msg(int id) => ChatMessage$User(
  id: id,
  sender: 'User',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: 'content',
);

class _LoadedSource extends ChatDataSource {
  _LoadedSource(int count) {
    upsertMessages([for (var id = 0; id < count; id++) _msg(id)]);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: count - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

/// Keeps what the viewport told it.
class _Claim implements ChatBodyPartDrag {
  _Claim({
    this.slop,
    this.startsAtMousePress = false,
    this.startsAtPress = false,
  });

  @override
  final double? slop;

  @override
  final bool startsAtMousePress;

  @override
  final bool startsAtPress;

  final List<String> heard = [];
  final List<Offset> places = [];
  Offset? press;

  @override
  void start(Offset press, Offset global) {
    heard.add('start');
    this.press = press;
    places.add(global);
  }

  @override
  void update(Offset global) {
    if (heard.last != 'update') heard.add('update');
    places.add(global);
  }

  @override
  void end({required bool cancelled}) =>
      heard.add(cancelled ? 'cancel' : 'end');
}

class _Body extends StatefulWidget {
  const _Body(this.selection, this.id, this.claim);

  final ChatSelectionController selection;
  final int id;
  final ChatBodyPartDrag claim;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> implements ChatNonTextBody {
  Object? _token;

  @override
  void initState() {
    super.initState();
    _token = widget.selection.putNonTextBody(widget.id, this);
  }

  @override
  void dispose() {
    widget.selection.removeNonTextBody(widget.id, token: _token);
    super.dispose();
  }

  @override
  Rect? get globalBounds => switch (context.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize =>
      box.localToGlobal(Offset.zero) & box.size,
    _ => null,
  };

  // The left half of the body takes the drag, the right half does not.
  @override
  ChatInlineHit? inlineHitAt(Offset globalOffset) {
    final bounds = globalBounds;
    if (bounds == null || !bounds.contains(globalOffset)) return null;
    return ChatInlineHit.bodyPart(
      messageId: widget.id,
      partId: #part,
      role: ChatBodyPartRole.activate,
      rect: bounds,
      drag: globalOffset.dx < bounds.center.dx ? widget.claim : null,
    );
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(key: ValueKey('body-${widget.id}'), width: 300, height: 60);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<ChatSelectionInteraction> heard;
  late ChatSelectionController selection;

  Future<void> mount(
    WidgetTester tester,
    _Claim claim, {
    ChatSelectionPolicy policy = const ChatSelectionPolicy.mobile(),
  }) async {
    heard = [];
    selection = ChatSelectionController(
      policy: policy,
      onInteraction: heard.add,
    );
    final source = _LoadedSource(40);
    final controller = ChatScrollController();
    addTearDown(selection.dispose);
    addTearDown(source.dispose);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatScrollView(
            dataSource: source,
            controller: controller,
            selectionController: selection,
            messageBuilder: (context, id, message, status, _) => Align(
              alignment: Alignment.centerLeft,
              child: _Body(selection, id, claim),
            ),
          ),
        ),
      ),
    );
    controller.jumpTo(39);
    await tester.pumpAndSettle();
  }

  // Message 37's part that claims.
  Offset part(WidgetTester tester) =>
      tester.getRect(find.byKey(const ValueKey('body-37'))).centerLeft +
      const Offset(40, 0);

  double topOf(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(const ValueKey('body-37'))).dy;

  testWidgets('a sideways drag is the part\'s: it hears the press, each move '
      'and the end, and nothing else comes of it', (tester) async {
    final diagnostics = RecordingDiagnostics.install();
    final claim = _Claim();
    await mount(tester, claim);
    final at = part(tester);
    final top = topOf(tester);
    final finger = await tester.startGesture(at);
    await finger.moveBy(const Offset(12, 0));
    expect(claim.heard, isEmpty);
    await finger.moveBy(const Offset(12, 2));
    expect(claim.heard, ['start']);
    // Once it is the part's, up and down is no scroll.
    await finger.moveBy(const Offset(30, 80));
    await tester.pump(const Duration(seconds: 1));
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, ['start', 'update', 'end']);
    expect(claim.press, at);
    expect(claim.places.first, at + const Offset(24, 2));
    expect(claim.places.last, at + const Offset(54, 82));
    expect(topOf(tester), top);
    expect(selection.selectedIds, isEmpty);
    expect(heard, isEmpty);
    expect(
      [
        for (final event in diagnostics.events)
          if (event.op == ChatSelectionOp.hit) event.fields['gesture'],
      ],
      [ChatBodyPartGesture.drag],
    );
  });

  testWidgets('a move that is vertical at the slop scrolls the list, and '
      'stays its', (tester) async {
    final claim = _Claim();
    await mount(tester, claim);
    final top = topOf(tester);
    final finger = await tester.startGesture(part(tester));
    await finger.moveBy(const Offset(4, 24));
    await finger.moveBy(const Offset(60, 40));
    await tester.pump();
    expect(topOf(tester), greaterThan(top + 30));
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
  });

  testWidgets('a press that stays is the long press, and the drag after it '
      'the span\'s', (tester) async {
    final claim = _Claim();
    await mount(tester, claim);
    final finger = await tester.startGesture(part(tester));
    await tester.pump(const Duration(milliseconds: 600));
    expect(selection.selectedIds, {37});
    await finger.moveBy(const Offset(60, 0));
    await finger.moveBy(const Offset(60, 0));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
    expect(selection.selectedIds, {37});
  });

  testWidgets('a tap is the part\'s activation, as without a claim', (
    tester,
  ) async {
    final claim = _Claim();
    await mount(tester, claim);
    await tester.tapAt(part(tester));
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
    expect(heard, [isA<ChatBodyPartActivated>()]);
  });

  testWidgets('in message selection the claim is not offered: the drag is '
      'the list\'s and a tap toggles', (tester) async {
    final claim = _Claim(startsAtMousePress: true);
    await mount(tester, claim);
    selection.startSelection(36);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(part(tester));
    await finger.moveBy(const Offset(40, 0));
    await finger.moveBy(const Offset(40, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
    final top = topOf(tester);
    await tester.dragFrom(part(tester), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(topOf(tester), greaterThan(top));
    await tester.tapAt(part(tester));
    await tester.pumpAndSettle();
    expect(selection.selectedIds, {36, 37});
    expect(claim.heard, isEmpty);
  });

  testWidgets('message selection that begins under the press takes the '
      'offer back', (tester) async {
    final claim = _Claim();
    await mount(tester, claim);
    final finger = await tester.startGesture(part(tester));
    selection.startSelection(36);
    await finger.moveBy(const Offset(40, 0));
    await finger.moveBy(const Offset(40, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
  });

  testWidgets('a place of the body without a claim leaves the drag alone', (
    tester,
  ) async {
    final claim = _Claim();
    await mount(tester, claim);
    await tester.dragFrom(
      part(tester) + const Offset(180, 0),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
  });

  testWidgets('a claim has its own slop', (tester) async {
    final claim = _Claim(slop: 40);
    await mount(tester, claim);
    final finger = await tester.startGesture(part(tester));
    await finger.moveBy(const Offset(38, 0));
    expect(claim.heard, isEmpty);
    await finger.moveBy(const Offset(4, 0));
    expect(claim.heard, ['start']);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a claim with a longer slop holds the pointer from the '
      'device\'s on: the list does not take it, and lifted there it is the '
      'tap', (tester) async {
    final claim = _Claim(slop: 40);
    await mount(tester, claim);
    final top = topOf(tester);
    var finger = await tester.startGesture(part(tester));
    await finger.moveBy(const Offset(20, 0));
    await finger.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(topOf(tester), top);
    await finger.moveBy(const Offset(21, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, ['start', 'end']);
    expect(heard, isEmpty);

    claim.heard.clear();
    finger = await tester.startGesture(part(tester));
    await finger.moveBy(const Offset(20, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
    expect(heard, [isA<ChatBodyPartActivated>()]);

    finger = await tester.startGesture(part(tester));
    await finger.moveBy(const Offset(20, 0));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
    expect(heard, hasLength(1));
  });

  testWidgets('a pointer taken away, and a list that goes, end the drag once', (
    tester,
  ) async {
    final claim = _Claim();
    await mount(tester, claim);
    var finger = await tester.startGesture(part(tester));
    await finger.moveBy(const Offset(40, 0));
    await finger.cancel();
    expect(claim.heard, ['start', 'cancel']);
    claim.heard.clear();
    finger = await tester.startGesture(part(tester));
    await finger.moveBy(const Offset(40, 0));
    await tester.pumpWidget(const SizedBox());
    expect(claim.heard, ['start', 'cancel']);
    await finger.up();
    expect(claim.heard, ['start', 'cancel']);
  });

  testWidgets('another finger does not take the drag over', (tester) async {
    final claim = _Claim();
    await mount(tester, claim);
    final at = part(tester);
    final finger = await tester.startGesture(at);
    await finger.moveBy(const Offset(40, 0));
    final other = await tester.startGesture(at + const Offset(20, 0));
    await other.moveBy(const Offset(40, 0));
    await other.up();
    expect(claim.heard, ['start']);
    await finger.moveBy(const Offset(10, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, ['start', 'update', 'end']);
    expect(claim.places.last, at + const Offset(50, 0));
  });

  testWidgets('wins over a horizontal drag of what is round the list', (
    tester,
  ) async {
    final claim = _Claim();
    await mount(tester, claim);
    var outer = 0;
    final list = tester.widget<MaterialApp>(find.byType(MaterialApp)).home!;
    await tester.pumpWidget(
      MaterialApp(
        home: GestureDetector(
          onHorizontalDragStart: (_) => outer++,
          child: list,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(part(tester), const Offset(60, 0));
    expect((claim.heard.first, outer), ('start', 0));
    await tester.dragFrom(
      part(tester) + const Offset(180, 0),
      const Offset(60, 0),
    );
    expect(outer, 1);
    await tester.pumpAndSettle();
  });

  group('a claim on the press itself', () {
    testWidgets('has a finger at once: a press that lifts is a drag that went '
        'nowhere, no tap', (tester) async {
      final claim = _Claim(startsAtPress: true);
      await mount(tester, claim);
      final at = part(tester);
      final finger = await tester.startGesture(at);
      expect(claim.heard, ['start']);
      expect(claim.press, at);
      await finger.up();
      await tester.pumpAndSettle();
      expect(claim.heard, ['start', 'end']);
      expect(heard, isEmpty);
    });

    testWidgets('goes on up and down, the list still and no long press', (
      tester,
    ) async {
      final claim = _Claim(startsAtPress: true);
      await mount(tester, claim);
      final top = topOf(tester);
      final finger = await tester.startGesture(part(tester));
      await finger.moveBy(const Offset(0, 60));
      await tester.pump(const Duration(seconds: 1));
      await finger.up();
      await tester.pumpAndSettle();
      expect(claim.heard, ['start', 'update', 'end']);
      expect(topOf(tester), top);
      expect(selection.selectedIds, isEmpty);
    });

    testWidgets('leaves a secondary press alone', (tester) async {
      final claim = _Claim(startsAtPress: true);
      await mount(tester, claim, policy: const ChatSelectionPolicy.desktop());
      final mouse = await tester.startGesture(
        part(tester),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryButton,
      );
      expect(claim.heard, isEmpty);
      await mouse.up();
      await tester.pumpAndSettle();
    });
  });

  group('a mouse', () {
    Future<TestGesture> press(WidgetTester tester, {int? buttons}) =>
        tester.startGesture(
          part(tester),
          kind: PointerDeviceKind.mouse,
          buttons: buttons ?? kPrimaryButton,
        );

    testWidgets('its press is the drag at once where the claim says so, and '
        'its click no tap', (tester) async {
      final claim = _Claim(startsAtMousePress: true);
      await mount(tester, claim, policy: const ChatSelectionPolicy.desktop());
      final mouse = await press(tester);
      expect(claim.heard, ['start']);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(claim.heard, ['start', 'end']);
      expect(heard, isEmpty);
    });

    testWidgets('its drag over other messages selects none', (tester) async {
      final claim = _Claim(startsAtMousePress: true);
      await mount(tester, claim, policy: const ChatSelectionPolicy.desktop());
      final mouse = await press(tester);
      await mouse.moveBy(const Offset(0, -130));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(claim.heard, ['start', 'update', 'end']);
      expect(selection.selectedIds, isEmpty);
    });

    testWidgets('without that a vertical drag selects messages, a sideways '
        'one is the part\'s', (tester) async {
      final claim = _Claim();
      await mount(tester, claim, policy: const ChatSelectionPolicy.desktop());
      var mouse = await press(tester);
      await mouse.moveBy(const Offset(20, 0));
      await mouse.up();
      expect(claim.heard, ['start', 'end']);
      claim.heard.clear();
      mouse = await press(tester);
      await mouse.moveBy(const Offset(0, -20));
      await mouse.moveBy(const Offset(0, -110));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(claim.heard, isEmpty);
      expect(selection.selectedIds, isNotEmpty);
    });

    testWidgets('a secondary press is the menu\'s; a finger waits for the '
        'slop', (tester) async {
      final claim = _Claim(startsAtMousePress: true);
      await mount(tester, claim, policy: const ChatSelectionPolicy.desktop());
      final mouse = await press(tester, buttons: kSecondaryButton);
      await mouse.up();
      final finger = await tester.startGesture(part(tester));
      expect(claim.heard, isEmpty);
      await finger.up();
      await tester.pumpAndSettle();
    });
  });

  test('a hit is equal with an equal claim alone', () {
    final claim = _Claim();
    ChatInlineHit hit(ChatBodyPartDrag? drag) => ChatInlineHit.bodyPart(
      messageId: 1,
      partId: #part,
      role: ChatBodyPartRole.activate,
      rect: Rect.zero,
      drag: drag,
    );
    expect(hit(claim), hit(claim));
    expect(hit(claim), isNot(hit(null)));
    expect(hit(claim), isNot(hit(_Claim())));
  });
}
