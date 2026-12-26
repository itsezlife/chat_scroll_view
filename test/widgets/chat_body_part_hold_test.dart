/// A body part's claim on a long press (`ChatBodyPartHold`), against the
/// message's long press and its span, the list's scroll, the tap and message
/// selection.
///
/// **Seam:** a mounted [ChatScrollView] whose rows register a fake non-text
/// body with one part that claims; observed through what the claim hears, the
/// scroll position, the selected set, the interactions and the diagnostics.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/testing.dart';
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

/// Keeps what the viewport told it; takes the press unless [takes] is false.
class _Claim implements ChatBodyPartHold {
  _Claim({this.takes = true});

  final bool takes;
  final List<String> heard = [];
  Offset? press;

  @override
  bool start(Offset press) {
    this.press = press;
    heard.add('start');
    return takes;
  }

  @override
  void end({required bool cancelled}) =>
      heard.add(cancelled ? 'cancel' : 'end');
}

class _Body extends StatefulWidget {
  const _Body(this.selection, this.id, this.claim);

  final ChatSelectionController selection;
  final int id;
  final ChatBodyPartHold claim;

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

  // The left half of the body takes the hold, the right half does not.
  @override
  ChatInlineHit? inlineHitAt(Offset globalOffset) {
    final bounds = globalBounds;
    if (bounds == null || !bounds.contains(globalOffset)) return null;
    return ChatInlineHit.bodyPart(
      messageId: widget.id,
      partId: #part,
      role: ChatBodyPartRole.activate,
      rect: bounds,
      hold: globalOffset.dx < bounds.center.dx ? widget.claim : null,
    );
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(key: ValueKey('body-${widget.id}'), width: 300, height: 60);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const held = Duration(milliseconds: 600);
  late List<ChatSelectionInteraction> heard;
  late ChatSelectionController selection;

  Future<void> mount(WidgetTester tester, _Claim claim) async {
    heard = [];
    selection = ChatSelectionController(onInteraction: heard.add);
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

  testWidgets('a press that stays is the part\'s until it lifts, and nothing '
      'else comes of it', (tester) async {
    final diagnostics = RecordingDiagnostics.install();
    final claim = _Claim();
    await mount(tester, claim);
    final at = part(tester);
    final finger = await tester.startGesture(at);
    await tester.pump(const Duration(milliseconds: 100));
    expect(claim.heard, isEmpty);
    await tester.pump(held);
    expect(claim.heard, ['start']);
    expect(claim.press, at);
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, ['start', 'end']);
    expect(selection.selectedIds, isEmpty);
    expect(heard, isEmpty);
    expect(
      [
        for (final event in diagnostics.events)
          if (event.op == ChatSelectionOp.hit)
            (event.fields['gesture'], event.fields['outcome']),
      ],
      [(ChatBodyPartGesture.longPress, ChatBodyPartOutcome.hold)],
    );
  });

  testWidgets('its moves scroll nothing and select nothing', (tester) async {
    final claim = _Claim();
    await mount(tester, claim);
    final top = topOf(tester);
    final finger = await tester.startGesture(part(tester));
    await tester.pump(held);
    await finger.moveBy(const Offset(20, -130));
    await finger.moveBy(const Offset(0, -20));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, ['start', 'end']);
    expect(topOf(tester), top);
    expect(selection.selectedIds, isEmpty);
  });

  testWidgets('a claim that does not take it leaves the message\'s long '
      'press', (tester) async {
    final claim = _Claim(takes: false);
    await mount(tester, claim);
    final finger = await tester.startGesture(part(tester));
    await tester.pump(held);
    await finger.up();
    await tester.pumpAndSettle();
    expect(claim.heard, ['start']);
    expect(selection.selectedIds, {37});
  });

  testWidgets('a tap, a scroll and a place without the claim are as '
      'before', (tester) async {
    final claim = _Claim();
    await mount(tester, claim);
    await tester.tapAt(part(tester));
    expect(heard, [isA<ChatBodyPartActivated>()]);
    final top = topOf(tester);
    await tester.dragFrom(part(tester), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(topOf(tester), greaterThan(top));
    await tester.longPressAt(part(tester) + const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
    expect(selection.selectedIds, {37});
  });

  testWidgets('in message selection the claim is not offered', (tester) async {
    final claim = _Claim();
    await mount(tester, claim);
    selection.startSelection(36);
    await tester.pumpAndSettle();
    await tester.longPressAt(part(tester));
    await tester.pumpAndSettle();
    expect(claim.heard, isEmpty);
    expect(selection.selectedIds, {36, 37});
  });

  testWidgets('a pointer taken away, and a list that goes, end the hold '
      'once', (tester) async {
    final claim = _Claim();
    await mount(tester, claim);
    var finger = await tester.startGesture(part(tester));
    await tester.pump(held);
    await finger.cancel();
    expect(claim.heard, ['start', 'cancel']);
    claim.heard.clear();
    finger = await tester.startGesture(part(tester));
    await tester.pump(held);
    await tester.pumpWidget(const SizedBox());
    expect(claim.heard, ['start', 'cancel']);
    await finger.up();
    expect(claim.heard, ['start', 'cancel']);
  });

  test('a hit is equal with an equal claim alone', () {
    final claim = _Claim();
    ChatInlineHit hit(ChatBodyPartHold? hold) => ChatInlineHit.bodyPart(
      messageId: 1,
      partId: #part,
      role: ChatBodyPartRole.activate,
      rect: Rect.zero,
      hold: hold,
    );
    expect(hit(claim), hit(claim));
    expect(hit(claim), isNot(hit(null)));
    expect(hit(claim), isNot(hit(_Claim())));
  });
}
