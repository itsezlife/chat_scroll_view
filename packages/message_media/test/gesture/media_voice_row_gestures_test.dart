/// The voice row in a chat list: its body part hits, what a tap on each
/// does, the input guard under a burst, refusals, an item heard once,
/// message selection, and what a screen reader gets.
///
/// **Seam:** `MessageMediaView` rows of a mounted `ChatScrollView` under a
/// `MediaItemPlaybackScope` with `FakeMediaItemPlayback`.
library;

import 'dart:ui' show Tristate;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show CustomSemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show AssetStage;

import '../support/row_chat.dart';

const _id = MediaItemId('a');
const _android = MessageMediaPolicy.android();

MessageMediaPolicy _withSpeed(MediaRowSpeed speed) => _android.copyWith(
  rows: _android.rows.copyWith(
    voice: _android.rows.voice.copyWith(speed: speed),
  ),
);

MediaItem _once() =>
    MediaItemFixtures.voice(id: 'a', lifetime: MediaLifetime.once);

void main() {
  late RowChat chat;
  setUp(() => chat = RowChat());

  List<MediaItem> voice() => [MediaItemFixtures.voice(id: 'a')];

  void arrive(WidgetTester tester) =>
      chat.producer.attempts.last.advance(AssetStage.full);

  Rect controlOf(WidgetTester tester) =>
      tester.getRect(find.byKey(const ValueKey('voice-disc')));

  Rect waveformOf(WidgetTester tester) =>
      tester.getRect(find.byType(MediaWaveformView));

  testWidgets("a tap on the control plays and pauses; the row's rest does "
      'the same', (tester) async {
    await chat.pump(tester, items: voice());
    arrive(tester);
    await tester.pump(const Duration(milliseconds: 400));
    final control = controlOf(tester).center;
    expect(chat.partAt(control), MediaPart.control);
    await chat.tap(tester, control);
    chat.later();
    await chat.tap(tester, waveformOf(tester).center);
    expect(chat.intents, ['toggle', 'toggle']);
    expect(chat.opened, isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('a burst of taps on the control toggles once', (tester) async {
    await chat.pump(tester, items: voice());
    arrive(tester);
    await tester.pump(const Duration(milliseconds: 400));
    for (var tap = 0; tap < 6; tap++) {
      await chat.tap(tester, controlOf(tester).center);
      chat.later(const Duration(milliseconds: 60));
    }
    expect(chat.intents, ['toggle']);
    chat.playback.toggle(_id);
    await tester.pumpAndSettle();
  });

  testWidgets('V-21: a file that is not here is fetched first', (tester) async {
    await chat.pump(tester, items: voice());
    chat.producer.attempts.last.awaitingUser();
    await tester.pump(const Duration(milliseconds: 400));
    final before = chat.producer.attempts.length;
    await chat.tap(tester, controlOf(tester).center);
    expect(chat.producer.attempts.length, before + 1);
    expect(chat.intents, isEmpty);
    await tester.pumpAndSettle();
  });

  group('the speed button', () {
    const cycle = MediaRowSpeed(tap: MediaSpeedTap.cycle, onRow: true);

    testWidgets('no preset has one on the row', (tester) async {
      await chat.pump(tester, items: voice());
      chat.playback.toggle(_id);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('1×'), findsNothing);
      chat.playback.toggle(_id);
      await tester.pumpAndSettle();
    });

    testWidgets("shows while the item is a slot's; a burst changes the speed "
        'once', (tester) async {
      await chat.pump(tester, items: voice(), policy: _withSpeed(cycle));
      expect(find.text('1×'), findsNothing);
      chat.playback.toggle(_id);
      await tester.pump(const Duration(milliseconds: 400));
      final button = tester.getCenter(find.text('1×'));
      expect(chat.partAt(button), MediaPart.speed);
      for (var tap = 0; tap < 6; tap++) {
        await chat.tap(tester, button);
        chat.later(const Duration(milliseconds: 60));
      }
      expect(chat.playback.intents.last, (
        name: 'setSpeed',
        id: _id,
        value: 1.5,
      ));
      expect(chat.intents, ['toggle', 'setSpeed']);
      expect(find.text('1.5×'), findsOneWidget);
      chat.playback.toggle(_id);
      await tester.pumpAndSettle();
    });

    testWidgets('goes back to the last other speed, or asks for the menu', (
      tester,
    ) async {
      await chat.pump(
        tester,
        items: voice(),
        policy: _withSpeed(
          const MediaRowSpeed(tap: MediaSpeedTap.toggle, onRow: true),
        ),
      );
      chat.playback
        ..toggle(_id)
        ..setSpeed(_id, 1.3);
      await tester.pump(const Duration(milliseconds: 400));
      for (final (text, next) in [('1.3×', 1.0), ('1×', 1.3)]) {
        chat.later();
        await chat.tap(tester, tester.getCenter(find.text(text)));
        expect(chat.playback.intents.last.value, next);
      }

      await chat.pump(
        tester,
        items: voice(),
        policy: _withSpeed(
          const MediaRowSpeed(tap: MediaSpeedTap.menu, onRow: true),
        ),
      );
      chat.later();
      await chat.tap(tester, tester.getCenter(find.text('1.3×')));
      expect(chat.speedMenus, [_id]);
      chat.playback.toggle(_id);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('a refused start is told each time, a later one not', (
    tester,
  ) async {
    await chat.pump(tester, items: voice());
    arrive(tester);
    await tester.pump(const Duration(milliseconds: 400));
    chat.playback.refuse(_id, MediaPlaybackRefusal.callActive);
    for (var tap = 0; tap < 2; tap++) {
      chat.later();
      await chat.tap(tester, controlOf(tester).center);
    }
    const told = (_id, MediaPlaybackRefusal.callActive);
    expect(chat.refused, [told, told]);

    chat.playback.refuse(_id, null);
    chat.later();
    await chat.tap(tester, controlOf(tester).center);
    expect(chat.refused, hasLength(2));
    // Another surface's refusal is not this row's.
    chat.playback.put(
      _id,
      const MediaPlaybackState.idle(refusal: MediaPlaybackRefusal.missing),
    );
    expect(chat.refused, hasLength(2));
    await tester.pumpAndSettle();
  });

  group('V-43: an item heard once never plays in the row', () {
    testWidgets('it opens its own surface', (tester) async {
      await chat.pump(tester, items: [_once()]);
      arrive(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await chat.tap(tester, controlOf(tester).center);
      expect(chat.intents, isEmpty);
      expect(chat.opened.single.items, [_id]);
      await tester.pumpAndSettle();
    });

    testWidgets('or is told to be played elsewhere', (tester) async {
      await chat.pump(
        tester,
        items: [_once()],
        policy: MessageMediaPolicy.web(platform: TargetPlatform.macOS),
      );
      arrive(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await chat.tap(tester, controlOf(tester).center);
      expect(chat.intents, isEmpty);
      expect(chat.opened, isEmpty);
      expect(chat.refused, [(_id, MediaPlaybackRefusal.elsewhereOnly)]);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('in message selection every part toggles the message', (
    tester,
  ) async {
    await chat.pump(tester, items: voice());
    chat.selection.toggle(0);
    await tester.pumpAndSettle();
    expect(tester.widget<ChromeInk>(find.byType(ChromeInk)).yieldsTap, isFalse);
    await chat.tap(tester, controlOf(tester).center);
    expect(chat.selection.selectedIds, isEmpty);
    expect(chat.intents, isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('a screen reader hears one node: what it is, that nobody heard '
      'it, its time; it plays it, moves it and changes its speed', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await chat.pump(
      tester,
      items: voice(),
      contentOpened: false,
      policy: _withSpeed(
        const MediaRowSpeed(tap: MediaSpeedTap.cycle, onRow: true),
      ),
    );
    arrive(tester);
    await tester.pump(const Duration(milliseconds: 400));
    final node = find.semantics.byLabel(RegExp('^Voice message.*Not played'));
    expect(node, findsOne);
    tester.semantics.tap(node);
    await tester.pump(const Duration(milliseconds: 400));
    expect(chat.intents, ['toggle']);
    expect(node.evaluate().single.value, '00:00');
    expect(node.evaluate().single.flagsCollection.isToggled, Tristate.isTrue);

    tester.semantics.increase(node);
    await tester.pump();
    expect(chat.playback.intents.last.value! as double, closeTo(0.05, 0.001));

    chat.later();
    tester.semantics.customAction(
      node,
      const CustomSemanticsAction(label: 'Playback speed: 1.0'),
    );
    await tester.pump();
    expect(chat.playback.intents.last.name, 'setSpeed');
    chat.playback.put(_id, const MediaPlaybackState.idle());
    await tester.pumpAndSettle();
    handle.dispose();
  });
}
