/// What is opened once and comes back to its row: nothing steps, neither as it
/// leaves the row nor as the row has it again.
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines; the
/// screen's own pixels, frame by frame.
library;

import 'dart:io' show Platform;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' show TextDirection, ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_player/testing.dart';
import 'package:mpx_ui/mpx_ui.dart' show MediaViewer;

import '../../../support/screen_frames.dart';
import '../../../support/sound_screen_rig.dart';
import '../../../support/test_account.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Where the frames are written to be looked at; nowhere by default.
  final strips = Platform.environment['ONCE_STRIPS'];
  const step = Duration(milliseconds: 8);

  // Pictures are read and decoded in real time.
  Future<void> load(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<SoundScreenRig> pump(
    WidgetTester tester,
    MediaItemKind kind, {
    required bool isOwn,
    required MediaLifetime lifetime,
    TextDirection? direction,
  }) async {
    final rig = await SoundScreenRig.pump(
      tester,
      direction: direction,
      videos: FakePlayerBackend(duration: const Duration(minutes: 1)),
      ending: (files, self) {
        final sound = kind == MediaItemKind.round
            ? BundledSounds.sunrise
            : BundledSounds.hello;
        final isSound =
            kind == MediaItemKind.round || kind == MediaItemKind.voice;
        return [
          ChatMessage.user(
            id: 59,
            sender: isOwn ? TestAccount.me.name : 'Ada',
            senderId: isOwn ? self : null,
            createdAt: DateTime(2026, 12, 26, 10),
            updatedAt: DateTime(2026, 12, 26, 10),
            content: '',
            hasMedia: true,
            media: [
              MediaItem(
                id: const MediaItemId('59.0'),
                descriptor: switch (kind) {
                  MediaItemKind.voice ||
                  MediaItemKind.round => files.sound(sound),
                  _ => files.photo(BundledPhotos.harbour),
                },
                kind: kind,
                audio: isSound ? sound.audio : null,
                lifetime: lifetime,
              ),
            ],
          ),
        ];
      },
    );
    await load(tester);
    return rig;
  }

  bool isAway() =>
      find.byType(ViewOnceScope).evaluate().isNotEmpty ||
      find.byType(MediaViewer).evaluate().isNotEmpty;

  const once = MediaLifetime.once;
  const timed = MediaLifetime.seconds(30);
  const rtl = TextDirection.rtl;
  for (final (name, kind, isOwn, lifetime, direction) in [
    ('voice', MediaItemKind.voice, true, once, null),
    ('round', MediaItemKind.round, true, once, null),
    ('photo', MediaItemKind.photo, true, once, null),
    ('video', MediaItemKind.video, true, once, null),
    ('got-voice', MediaItemKind.voice, false, once, null),
    ('got-round', MediaItemKind.round, false, once, null),
    ('got-photo', MediaItemKind.photo, false, once, null),
    ('got-video', MediaItemKind.video, false, once, null),
    ('got-photo-timed', MediaItemKind.photo, false, timed, null),
    ('rtl-voice', MediaItemKind.voice, true, once, rtl),
    ('rtl-photo', MediaItemKind.photo, true, once, rtl),
  ]) {
    testWidgets('$name: the row, its flight and the row again', (tester) async {
      final rig = await pump(
        tester,
        kind,
        isOwn: isOwn,
        lifetime: lifetime,
        direction: direction,
      );
      final media = tester.getRect(
        find.descendant(
          of: rig.row(59),
          matching: find.byType(MessageMediaView),
        ),
      );
      final layout = tester
          .widget<MessageMediaBubbleLayout>(rig.row(59))
          .layout;
      final row = switch (layout.blocks.first) {
        MediaBlock$Round(:final circle) => circle.shift(media.topLeft),
        _ => layout.cells.single.rect.shift(media.topLeft),
      };
      final steps = <String, double>{};
      ScreenFrame? last;
      Future<void> look(String at) async {
        final frame = await ScreenFrame.take(tester);
        if (last case final last?) steps[at] = frame.changedFrom(last, row);
        last = frame;
        if (strips != null) {
          await frame.save(tester, '$strips/$name-$at.png');
        }
      }

      Future<void> tap() => tester.tapAt(
        kind == MediaItemKind.voice
            ? (direction == rtl
                  ? row.centerRight - const Offset(30, 0)
                  : row.centerLeft + const Offset(30, 0))
            : row.center,
      );

      await look('open-000-row');
      await tap();
      for (var i = 1; i < 30 && !isAway(); i++) {
        await tester.pump(i == 1 ? Duration.zero : step);
      }
      expect(isAway(), isTrue, reason: 'it opened');
      await look('open-001-first');
      if (strips != null) {
        for (var i = 2; i < 100; i++) {
          await tester.pump(step);
          await look('open-${'$i'.padLeft(3, '0')}');
        }
      }
      const slight = 0.02;
      expect(
        steps['open-001-first'],
        lessThan(slight),
        reason: 'the first frame of the way is the row',
      );
      await rig.settle();
      await load(tester);
      // What was got to be seen once does not come back.
      if (!isOwn && lifetime == once) return rig.leave();
      // Half of it is heard, so that its waveform has drained that far.
      if (rig.engines.live.singleOrNull case final engine?) {
        engine.advance(engine.state.value.duration! ~/ 2);
        await rig.settle(2);
      }
      await look('there');

      await tester.tap(
        find.byKey(switch (kind) {
          MediaItemKind.voice ||
          MediaItemKind.round => ViewOnceSurface.closeKey,
          _ => const ValueKey('mpx-viewer-back'),
        }),
      );
      var frames = 0;
      while (isAway()) {
        await tester.pump(step);
        // All of the way is looked at for the strips alone: no way back is
        // shorter than 240 ms.
        if (strips == null && frames < 30) {
          frames++;
          continue;
        }
        await look(
          'close-${'$frames'.padLeft(3, '0')}${isAway() ? '' : '-row'}',
        );
        expect(frames++, lessThan(300));
      }
      final landing = steps.entries.last;
      final flying = steps.entries.elementAt(steps.length - 2);
      final after = <double>[];
      for (var i = 0; i < 40; i++) {
        await tester.pump(step);
        if (strips == null && i > 3 && i % 6 != 0) continue;
        await look('rest-${'$i'.padLeft(3, '0')}');
        after.add(steps.entries.last.value);
      }
      final most = after.reduce((a, b) => a > b ? a : b);
      printOnFailure(
        '$name: leaves ${steps['open-001-first']}, before landing '
        '${flying.value}, lands ${landing.value}, rests $most',
      );
      expect(
        landing.value,
        lessThan(slight),
        reason: 'the row is the last frame of the way back',
      );
      expect(most, lessThan(slight), reason: 'nothing steps after it');
      // The row has loaded by now: it leaves with its picture as well.
      if (kind case MediaItemKind.photo || MediaItemKind.video) {
        await look('again-000-row');
        await tap();
        for (var i = 1; i < 30 && !isAway(); i++) {
          await tester.pump(i == 1 ? Duration.zero : step);
        }
        expect(isAway(), isTrue, reason: 'it opened again');
        await look('again-001-first');
        expect(
          steps['again-001-first'],
          lessThan(slight),
          reason: 'the first frame of the way is the loaded row',
        );
        await rig.settle();
        await tester.tap(find.byKey(const ValueKey('mpx-viewer-back')));
        await rig.settle();
      }
      // Its time runs out before the test does.
      if (lifetime == timed) await rig.passes(const Duration(seconds: 31));
      await rig.leave();
    });
  }
}
