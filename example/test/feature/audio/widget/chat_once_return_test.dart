/// What is opened once leaves its row from where it is drawn there and comes
/// back to it: whatever the bubble holds beside it, on every frame, and with
/// no step once the row has it again.
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines.
library;

import 'dart:ui' show Rect, TextDirection;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_player/testing.dart';
import 'package:mpx_ui/mpx_ui.dart' show MediaViewer;

import '../../../support/sound_screen_rig.dart';
import '../../../support/test_account.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// A chat that ends in [kind], opened once, with [caption] under it; under
  /// another of the same sender's when it is [grouped].
  Future<SoundScreenRig> pump(
    WidgetTester tester, {
    required MediaItemKind kind,
    bool isOwn = true,
    bool grouped = false,
    String caption = '',
    TextDirection direction = TextDirection.ltr,
  }) async {
    final rig = await SoundScreenRig.pump(
      tester,
      direction: direction,
      videos: FakePlayerBackend(duration: const Duration(minutes: 1)),
      ending: (files, self) {
        ChatMessage message(int id, {required bool isOwn, MediaItem? item}) =>
            ChatMessage.user(
              id: id,
              sender: isOwn ? TestAccount.me.name : 'Ada',
              senderId: isOwn ? self : null,
              createdAt: DateTime(2026, 12, 26, 10),
              updatedAt: DateTime(2026, 12, 26, 10),
              content: item == null ? 'Before' : caption,
              hasMedia: item != null,
              media: [?item],
            );
        final sound = kind == MediaItemKind.round
            ? BundledSounds.sunrise
            : BundledSounds.hello;
        final isSound =
            kind == MediaItemKind.round || kind == MediaItemKind.voice;
        return [
          message(58, isOwn: isOwn == grouped),
          message(
            59,
            isOwn: isOwn,
            item: MediaItem(
              id: const MediaItemId('59.0'),
              descriptor: isSound
                  ? files.sound(sound)
                  : files.photo(BundledPhotos.harbour),
              kind: kind,
              audio: isSound ? sound.audio : null,
              lifetime: MediaLifetime.once,
            ),
          ),
        ];
      },
    );
    await rig.transfers();
    return rig;
  }

  // The media of a voice, the circle of a round video: in the row and on the
  // surface.
  Rect soundIn(WidgetTester tester, Finder within) {
    final view = find.descendant(
      of: within,
      matching: find.byType(MessageMediaView),
    );
    return tester.getRect(view);
  }

  Rect rowPart(WidgetTester tester, SoundScreenRig rig, MediaItemKind kind) {
    final media = soundIn(tester, rig.row(59));
    if (kind != MediaItemKind.round) return media;
    final layout = tester.widget<MessageMediaBubbleLayout>(rig.row(59)).layout;
    return layout.blocks.whereType<MediaBlock$Round>().single.circle.shift(
      media.topLeft,
    );
  }

  Rect? flying(WidgetTester tester, MediaItemKind kind) {
    final surface = find.byType(ViewOnceScope);
    if (surface.evaluate().isEmpty) return null;
    return kind == MediaItemKind.round
        ? tester.getRect(find.byType(ViewOnceRound))
        : soundIn(tester, surface);
  }

  void same(Rect a, Rect b, String reason) {
    for (final (x, y) in [
      (a.left, b.left),
      (a.top, b.top),
      (a.right, b.right),
      (a.bottom, b.bottom),
    ]) {
      expect(x, moreOrLessEquals(y, epsilon: 0.5), reason: '$reason: $a, $b');
    }
  }

  Future<void> tapRow(WidgetTester tester, Rect part, MediaItemKind kind) =>
      tester.tapAt(
        kind == MediaItemKind.voice
            ? part.centerLeft + const Offset(30, 0)
            : part.center,
      );

  /// Opens it and closes it, and looks at each frame.
  Future<void> thereAndBack(
    WidgetTester tester,
    SoundScreenRig rig,
    MediaItemKind kind, {
    bool comesBack = true,
  }) async {
    const step = Duration(milliseconds: 8);
    final row = rowPart(tester, rig, kind);
    await tapRow(tester, row, kind);
    Rect? first;
    for (var i = 0; i < 20 && first == null; i++) {
      await tester.pump(i == 0 ? Duration.zero : step);
      first = flying(tester, kind);
    }
    same(first!, row, 'it leaves from its row');
    await rig.settle();
    expect(
      (flying(tester, kind)!.center - row.center).distance,
      greaterThan(20),
      reason: 'it went somewhere',
    );
    if (!comesBack) {
      await tester.tap(find.byKey(ViewOnceSurface.closeKey));
      await rig.settle(40);
      return;
    }

    await tester.tap(find.byKey(ViewOnceSurface.closeKey));
    Rect? last;
    var away = double.infinity;
    for (var i = 0; i < 200; i++) {
      await tester.pump(step);
      final now = flying(tester, kind);
      if (now == null) break;
      final left = (now.center - row.center).distance;
      expect(left, lessThanOrEqualTo(away + 0.01), reason: 'frame $i');
      (last, away) = (now, left);
    }
    expect(flying(tester, kind), isNull, reason: 'it is back');
    same(last!, rowPart(tester, rig, kind), 'the last frame and the row');
    await rig.settle();
    same(rowPart(tester, rig, kind), row, 'the row has not moved');
  }

  for (final (word, kind) in [
    ('a voice', MediaItemKind.voice),
    ('a round video', MediaItemKind.round),
  ]) {
    group(word, () {
      for (final direction in TextDirection.values) {
        final rtl = direction == TextDirection.rtl;
        for (final (name, grouped, caption) in [
          ('under a name', false, ''),
          ('in a group, without the name', true, ''),
          ('under a name, with a caption', false, 'Do you hear the bells?'),
          ('with a caption wider than it', true, 'Bells and birds, ' * 6),
        ]) {
          testWidgets('own, $name${rtl ? ', from the right' : ''}', (
            tester,
          ) async {
            final rig = await pump(
              tester,
              kind: kind,
              grouped: grouped,
              caption: caption,
              direction: direction,
            );
            await thereAndBack(tester, rig, kind);
            await rig.leave();
          });
        }
        testWidgets("another's, under a name${rtl ? ', from the right' : ''}: "
            'it leaves from its row', (tester) async {
          final rig = await pump(
            tester,
            kind: kind,
            isOwn: false,
            direction: direction,
          );
          await thereAndBack(tester, rig, kind, comesBack: false);
          await rig.leave();
        });
      }
    });
  }

  for (final (word, kind) in [
    ('photo', MediaItemKind.photo),
    ('video', MediaItemKind.video),
  ]) {
    for (final (name, grouped, caption) in [
      ('under a name', false, ''),
      ('under a name, with a caption', false, 'By the lake'),
      ('without the name', true, ''),
    ]) {
      testWidgets('own $word, $name: its viewer flies from and to the '
          'cell', (tester) async {
        final rig = await pump(
          tester,
          kind: kind,
          grouped: grouped,
          caption: caption,
        );
        final state = MessageMediaStateScope.maybeOf(
          tester.element(rig.row(59)),
        )!;
        const id = MediaItemId('59.0');
        final media = soundIn(tester, rig.row(59));
        final cell = tester
            .widget<MessageMediaBubbleLayout>(rig.row(59))
            .layout
            .cells
            .single
            .rect
            .shift(media.topLeft);
        same(state.rectOf(id)!, cell, 'the state knows the cell');
        await tester.tapAt(cell.center);
        await rig.settle();
        final viewer = tester.widget<MediaViewer>(find.byType(MediaViewer));
        await tester.tap(find.byKey(const ValueKey('mpx-viewer-back')));
        var frames = 0;
        while (find.byType(MediaViewer).evaluate().isNotEmpty) {
          same(viewer.bridge!.originOf(0)!.rect, cell, 'frame $frames');
          await tester.pump(const Duration(milliseconds: 8));
          expect(frames++, lessThan(300));
        }
        same(state.rectOf(id)!, cell, 'the row has not moved');
        await rig.leave();
      });
    }
  }

  testWidgets('it goes to where the row is by then', (tester) async {
    final rig = await pump(tester, kind: MediaItemKind.voice);
    final row = rowPart(tester, rig, MediaItemKind.voice);
    await tapRow(tester, row, MediaItemKind.voice);
    await rig.settle();
    await tester.tap(find.byKey(ViewOnceSurface.closeKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    rig.keyboard.rest(200);
    Rect? last;
    for (var i = 0; i < 200; i++) {
      final now = flying(tester, MediaItemKind.voice);
      if (now == null) break;
      last = now;
      await tester.pump(const Duration(milliseconds: 8));
    }
    same(last!, rowPart(tester, rig, MediaItemKind.voice), 'the row');
    expect(find.byType(ChatScreen), findsOneWidget);
    await rig.leave();
  });
}
