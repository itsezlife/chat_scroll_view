/// A message with two text bodies, its caption and a transcript: each keeps
/// its own entry, a range never crosses from one to the other, and the
/// facade says which one it is in while the subject stays the message.
///
/// **Seam:** [ChatSelectionController] and a mounted [ChatScrollView] whose
/// row stacks two [ChatMarkdownBody]s of one message; observed through the
/// facade, the clipboard writer and the interactions.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_md/flutter_md.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chat_message.dart';

const _caption = 'Alpha beta gamma';
const _transcript = 'delta epsilon zeta';

Markdown _plain(String text) => Markdown(
  markdown: text,
  blocks: [
    MD$Paragraph(
      text: text,
      spans: [MD$Span(start: 0, end: text.length, text: text)],
    ),
  ],
);

IChatMessage _msg(int id) => ChatMessage$User(
  id: id,
  sender: 'User',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: 'content $id',
);

class _Source extends ChatDataSource {
  _Source(int count) {
    upsertMessages([for (var id = 1; id <= count; id++) _msg(id)]);
    seedBoundaries(
      oldestKnownId: 1,
      newestKnownId: count,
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

/// Names the transcript for the message menu, as a row that plays does.
final class _TranscriptPart implements ChatNonTextBody {
  _TranscriptPart(this.messageId, this.rectOf);

  final int messageId;
  final Rect Function() rectOf;

  @override
  Rect? get globalBounds => rectOf();

  @override
  ChatInlineHit? inlineHitAt(Offset globalOffset) {
    final rect = rectOf();
    if (!rect.contains(globalOffset)) return null;
    return ChatInlineHit.bodyPart(
      messageId: messageId,
      partId: #transcript,
      role: ChatBodyPartRole.text,
      rect: rect,
    );
  }
}

final class _Tint extends ChatTextUnderlay {
  final List<List<Rect>> drawn = [];

  @override
  void paint(Canvas canvas, Size size, ChatTextBoxesOf boxesOf) =>
      drawn.add(boxesOf(0, 6, 13));

  void move() => notifyListeners();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ChatSelectionController selection;
  late List<ChatTextCopy> copies;
  late List<ChatMessageMenuRequest> idleTaps;

  const captionKey = ValueKey('caption');
  const transcriptKey = ValueKey('transcript');

  ChatSelectionController facade(ChatSelectionPolicy policy) {
    copies = [];
    final controller = ChatSelectionController(
      policy: policy,
      copyWriter: (copy) async => copies.add(copy),
    );
    addTearDown(controller.dispose);
    return selection = controller;
  }

  Future<void> pump(
    WidgetTester tester, {
    required ChatSelectionPolicy policy,
    int count = 1,
    ChatTextUnderlay? underlay,
  }) async {
    facade(policy);
    idleTaps = [];
    final source = _Source(count);
    final scroll = ChatScrollController();
    addTearDown(source.dispose);
    addTearDown(scroll.dispose);
    for (var id = 1; id <= count; id++) {
      selection
        ..putBody(id, _plain(_caption))
        ..putBody(id, _plain(_transcript), body: ChatTextBody.transcript);
    }
    selection.putNonTextBody(
      1,
      _TranscriptPart(1, () => tester.getRect(find.byKey(transcriptKey).first)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatScrollView(
            dataSource: source,
            controller: scroll,
            selectionController: selection,
            onIdleMessageTap: idleTaps.add,
            messageBuilder: (context, id, message, status, layout) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ChatMarkdownBody(
                  key: id == 1 ? captionKey : null,
                  controller: selection,
                  messageId: id,
                ),
                const SizedBox(height: 20),
                ChatMarkdownBody(
                  key: id == 1 ? transcriptKey : null,
                  controller: selection,
                  messageId: id,
                  body: ChatTextBody.transcript,
                  underlay: underlay,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Offset inside(WidgetTester tester, Key key) =>
      tester.getRect(find.byKey(key)).topLeft + const Offset(20, 6);

  group('registry', () {
    test('each body has its own entry, the surface is the message', () {
      final it = facade(const ChatSelectionPolicy.desktop());
      it.putBody(1, _plain(_caption));
      final token = it.putBody(
        1,
        _plain(_transcript),
        body: ChatTextBody.transcript,
      );
      expect(it.bodyOf(1)!.text, _caption);
      expect(it.bodyOf(1, body: ChatTextBody.transcript)!.text, _transcript);
      it.removeBody(1, token: token, body: ChatTextBody.transcript);
      expect(it.hasBody(1), isTrue);
      expect(it.hasBody(1, body: ChatTextBody.transcript), isFalse);
    });

    test('a message may have the transcript alone; entering takes it', () {
      final it = facade(const ChatSelectionPolicy.desktop())
        ..putBody(1, _plain(_transcript), body: ChatTextBody.transcript);
      expect(it.enterTextSelection(1), isTrue);
      expect(it.textSelectionBody, ChatTextBody.transcript);
      expect(it.textSelectionPlainText(), _transcript);
    });

    test('closing the transcript a range is in ends the selection; closing '
        'the other does not', () {
      final it = facade(const ChatSelectionPolicy.desktop());
      void open() =>
          it.putBody(1, _plain(_transcript), body: ChatTextBody.transcript);
      it.putBody(1, _plain(_caption));
      open();
      it
        ..enterTextSelection(1, body: ChatTextBody.message)
        ..removeBody(1, body: ChatTextBody.transcript);
      expect(it.textSelectionPlainText(), _caption);
      open();
      it
        ..enterTextSelection(1, body: ChatTextBody.transcript)
        ..removeBody(1, body: ChatTextBody.transcript);
      expect(it.isTextSelectionActive, isFalse);
      expect(it.textSelectionBody, isNull);
    });

    test('Select All selects the body the range is in', () {
      final it = facade(const ChatSelectionPolicy.desktop())
        ..putBody(1, _plain(_caption))
        ..putBody(1, _plain(_transcript), body: ChatTextBody.transcript);
      for (final (body, text) in [
        (ChatTextBody.transcript, _transcript),
        (ChatTextBody.message, _caption),
      ]) {
        it.armTextSelection(1, body: body);
        expect(it.selectAllText(), isTrue);
        expect(it.textSelectionSubject, 1);
        expect(it.textSelectionBody, body);
        expect(it.textSelectionPlainText(), text);
      }
    });
  });

  group('desktop', () {
    for (final (from, to, body, text) in [
      (captionKey, transcriptKey, ChatTextBody.message, _caption),
      (transcriptKey, captionKey, ChatTextBody.transcript, _transcript),
    ]) {
      testWidgets('a drag that starts in the ${from.value} cannot extend into '
          'the ${to.value}', (tester) async {
        await pump(tester, policy: const ChatSelectionPolicy.desktop());
        final start = inside(tester, from);
        final gesture = await tester.startGesture(
          start,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        for (final at in [
          start + const Offset(40, 0),
          start + const Offset(80, 0),
          Offset.lerp(start, inside(tester, to), .5)!,
          inside(tester, to),
          inside(tester, to) + const Offset(60, 0),
        ]) {
          await gesture.moveTo(at);
          await tester.pump();
          if (selection.textSelection case final range?) {
            expect(range.base.documentId, range.extent.documentId);
          }
        }
        await gesture.up();
        await tester.pumpAndSettle();
        expect(selection.textSelectionSubject, 1);
        expect(selection.textSelectionBody, body);
        final selected = selection.textSelectionPlainText()!;
        expect(text, contains(selected));
      });
    }

    testWidgets('copy names the body it is from; the key selects all of it', (
      tester,
    ) async {
      await pump(tester, policy: const ChatSelectionPolicy.desktop());
      final at = inside(tester, transcriptKey);
      final gesture = await tester.startGesture(
        at,
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selection.selectAllText(), isTrue);
      expect(await selection.copyTextSelection(), isTrue);
      expect(copies.single.plainText, _transcript);
      expect(copies.single.messageId, 1);
      expect(copies.single.body, ChatTextBody.transcript);
    });
  });

  group('mobile', () {
    testWidgets('in a selected message a long press takes the word of the '
        'body it is on, and moves from one to the other', (tester) async {
      await pump(tester, policy: const ChatSelectionPolicy.mobile());
      selection.toggle(1);
      await tester.pumpAndSettle();
      for (final (key, body, word) in [
        (transcriptKey, ChatTextBody.transcript, 'delta'),
        (captionKey, ChatTextBody.message, 'Alpha'),
      ]) {
        final gesture = await tester.startGesture(inside(tester, key));
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(selection.textSelectionBody, body);
        expect(selection.textSelectionPlainText(), word);
        expect(selection.selectedIds, {1});
      }
    });

    testWidgets('a tap on a text part is the tap of the message', (
      tester,
    ) async {
      await pump(tester, policy: const ChatSelectionPolicy.mobile());
      await tester.tapAt(inside(tester, transcriptKey));
      await tester.pumpAndSettle();
      expect(idleTaps.single.partId, #transcript);
      selection.toggle(1);
      await tester.pumpAndSettle();
      await tester.tapAt(inside(tester, transcriptKey));
      await tester.pumpAndSettle();
      expect(selection.selectedIds, isEmpty);
    });
  });

  testWidgets('what is drawn under the text is told where the text is, and '
      'repaints alone', (tester) async {
    final tint = _Tint();
    addTearDown(tint.dispose);
    await pump(
      tester,
      policy: const ChatSelectionPolicy.mobile(),
      underlay: tint,
    );
    final text = tester.getRect(find.byKey(transcriptKey));
    final box = tint.drawn.last.single;
    expect(box.left, greaterThan(0));
    expect(box.right, lessThan(text.width));
    final before = tint.drawn.length;
    tint.move();
    await tester.pump();
    expect(tint.drawn.length, before + 1);
  });
}
