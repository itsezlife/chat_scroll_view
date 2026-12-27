/// Selecting messages moves a row or leaves it, and lays nothing out again:
/// what others sent makes room for the check, what the user sent stays where
/// it is.
///
/// **Seam:** `ChatScreen` over the composed dependencies, a message held to
/// select it.
library;

import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_row_frame.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/sound_screen_rig.dart';
import '../../../support/test_account.dart';

enum _Kind { text, emoji, voice, round, photo, caption }

void main() {
  const long =
      'The ferry is late again, so do not wait for me with the dinner '
      'tonight, just begin with it.';

  Future<SoundScreenRig> pump(
    WidgetTester tester,
    _Kind kind, {
    TextDirection direction = TextDirection.ltr,
  }) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 832);
    addTearDown(tester.view.reset);
    return SoundScreenRig.pump(
      tester,
      direction: direction,
      ending: (files, self) => [
        for (final (id, isOwn) in [(58, false), (59, true)])
          ChatMessage.user(
            id: id,
            sender: isOwn ? TestAccount.me.name : 'Ada',
            senderId: isOwn ? self : null,
            createdAt: DateTime(2026, 12, 26, 10),
            updatedAt: DateTime(2026, 12, 26, 10),
            content: switch (kind) {
              _Kind.text || _Kind.caption => long,
              _Kind.emoji => '👍',
              _ => '',
            },
            hasMedia: kind != _Kind.text && kind != _Kind.emoji,
            media: [
              if (kind == _Kind.photo || kind == _Kind.caption)
                MediaItem(
                  id: MediaItemId('$id.0'),
                  descriptor: files.photo(BundledPhotos.harbour),
                  kind: MediaItemKind.photo,
                ),
              if (kind == _Kind.voice || kind == _Kind.round)
                MediaItem(
                  id: MediaItemId('$id.0'),
                  descriptor: files.sound(
                    kind == _Kind.round
                        ? BundledSounds.sunrise
                        : BundledSounds.hello,
                  ),
                  kind: kind == _Kind.round
                      ? MediaItemKind.round
                      : MediaItemKind.voice,
                  audio: kind == _Kind.round
                      ? BundledSounds.sunrise.audio
                      : BundledSounds.hello.audio,
                ),
            ],
          ),
      ],
    );
  }

  RenderMessageRowFrame rowOf(WidgetTester tester, int id) =>
      tester.renderObject(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) => widget is MessageBubble && widget.message.id == id,
          ),
          matching: find.byType(MessageRowFrame),
        ),
      );

  // The avatar, if there is one, is before it.
  RenderBox bubbleOf(WidgetTester tester, int id) {
    late RenderBox last;
    rowOf(tester, id).visitChildren((child) => last = child as RenderBox);
    return last;
  }

  Offset placeOf(WidgetTester tester, int id) =>
      bubbleOf(tester, id).localToGlobal(Offset.zero);

  ChatSelectionController selectionOf(WidgetTester tester) => tester
      .widget<ChatScrollView>(find.byType(ChatScrollView))
      .selectionController!;

  for (final kind in _Kind.values) {
    for (final direction in TextDirection.values) {
      testWidgets('${kind.name}, ${direction.name}', (tester) async {
        final rig = await pump(tester, kind, direction: direction);
        await rig.transfers();
        final before = {
          for (final id in [58, 59])
            id: (
              row: rowOf(tester, id),
              bubble: bubbleOf(tester, id),
              height: rowOf(tester, id).size.height,
              size: bubbleOf(tester, id).size,
              at: placeOf(tester, id),
            ),
        };
        const slot = ChatSelectionMetrics.slotWidth;
        final way = direction == TextDirection.ltr ? 1.0 : -1.0;
        void kept(String when) {
          for (final MapEntry(key: id, value: was) in before.entries) {
            final of = 'message $id, $when';
            expect(rowOf(tester, id), same(was.row), reason: of);
            expect(bubbleOf(tester, id), same(was.bubble), reason: of);
            expect(rowOf(tester, id).size.height, was.height, reason: of);
            expect(bubbleOf(tester, id).size, was.size, reason: of);
            expect(placeOf(tester, id).dy, was.at.dy, reason: of);
          }
          expect(
            placeOf(tester, 59),
            before[59]!.at,
            reason: 'own stays, $when',
          );
        }

        final selection = selectionOf(tester)..startSelection(59);
        var last = 0.0;
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          kept('opening, frame $i');
          final moved = way * (placeOf(tester, 58).dx - before[58]!.at.dx);
          expect(moved, inInclusiveRange(last - 1e-6, slot + 1e-6));
          last = math.max(last, moved);
        }
        expect(last, moreOrLessEquals(slot));

        selection.toggle(58);
        await rig.settle(10);
        kept('both selected');

        selection.clear();
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          kept('closing, frame $i');
        }
        expect(placeOf(tester, 58), before[58]!.at);
        await rig.leave();
      });
    }
  }
}
