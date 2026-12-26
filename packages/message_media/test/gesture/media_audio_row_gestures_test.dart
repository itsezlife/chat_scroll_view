/// The audio row in a chat list: its body part hits, what a tap on each
/// does, the input guard under a burst, message selection, and what a screen
/// reader gets.
///
/// **Seam:** `MessageMediaView` rows of a mounted `ChatScrollView` with a
/// `ChatSelectionController` (clock injected), under a
/// `MediaItemPlaybackScope` with `FakeMediaItemPlayback`; observed through
/// the playback's intents, the producer's attempts, the viewer requests, the
/// selected set and the semantics tree.
library;

import 'dart:ui' show SemanticsAction, Tristate;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;

import '../support/media_scopes.dart';

final class _Message implements IChatMessage {
  _Message(this.id);

  @override
  final int id;

  @override
  String get sender => 'host';

  @override
  DateTime get createdAt => DateTime(2026);

  @override
  DateTime get updatedAt => DateTime(2026);
}

final class _Source extends ChatDataSource {
  _Source() {
    upsertMessage(_Message(0));
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: 0,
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

const _id = MediaItemId('a');
const _length = Duration(minutes: 3, seconds: 20);

void main() {
  late FakeAssetProducer producer;
  late ContentAssetScope scope;
  late FakeMediaItemPlayback playback;
  late ChatSelectionController selection;
  late RecordingDiagnostics diagnostics;
  late List<MediaViewerRequest> opened;
  late Duration now;

  setUp(() {
    producer = FakeAssetProducer();
    scope = ContentAssetScope.withMedia(producer: producer);
    playback = FakeMediaItemPlayback(length: _length);
    diagnostics = RecordingDiagnostics.install();
    opened = [];
    now = Duration.zero;
    addTearDown(scope.dispose);
    addTearDown(playback.dispose);
  });

  Future<void> pump(
    WidgetTester tester, [
    MessageMediaPolicy policy = const MessageMediaPolicy.android(),
    MediaSendState sendState = MediaSendState.none,
    MediaItem? item,
  ]) async {
    selection = ChatSelectionController(
      policy: const ChatSelectionPolicy.mobile(),
      monotonicClock: () => now,
    );
    final controller = ChatScrollController();
    final source = _Source();
    addTearDown(selection.dispose);
    addTearDown(controller.dispose);
    addTearDown(source.dispose);
    final items = [item ?? MediaItemFixtures.audio(id: 'a')];
    await tester.pumpWidget(
      MediaScopes.wrap(
        MaterialApp(
          home: ContentAssetProvider(
            scope: scope,
            child: MediaItemPlaybackScope(
              playback: playback,
              child: Scaffold(
                body: SizedBox(
                  width: 400,
                  height: 600,
                  child: ChatScrollView(
                    dataSource: source,
                    controller: controller,
                    selectionController: selection,
                    messageBuilder: (context, id, message, status, layout) =>
                        Align(
                          alignment: Alignment.centerLeft,
                          child: MessageMediaView(
                            layout: policy.layout(
                              MediaLayoutInput(
                                text: MediaScopes.text,
                                items: items,
                                availableWidth: 300,
                              ),
                            ),
                            items: items,
                            policy: policy,
                            selection: selection,
                            messageId: id,
                            onOpenViewer: opened.add,
                            sendState: sendState,
                          ),
                        ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Offset controlAt(WidgetTester tester) =>
      tester.getCenter(find.byType(MediaStatusControl));

  Offset nameAt(WidgetTester tester) =>
      tester.getTopLeft(find.text('Morning')) + const Offset(4, 4);

  Offset lineAt(WidgetTester tester, double share) {
    final bar = tester.getRect(find.byType(MediaSeekBar));
    return Offset(bar.left + bar.width * share, bar.center.dy);
  }

  Future<void> tap(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump();
  }

  void later() => now += const Duration(seconds: 1);

  MediaPart? partAt(Offset at) => switch (selection.resolveInlineHit(0, at)) {
    ChatInlineHit$BodyPart(:final MediaHitPart partId) => partId.part,
    _ => null,
  };

  List<String> intents() => [for (final it in playback.intents) it.name];

  testWidgets('the control, the seek line while it shows, and the rest of '
      'the row are its parts', (tester) async {
    await pump(tester);
    expect(partAt(controlAt(tester)), MediaPart.control);
    expect(partAt(nameAt(tester)), MediaPart.content);
    expect(partAt(lineAt(tester, 0.5)), MediaPart.content);

    playback.toggle(_id);
    await tester.pumpAndSettle();
    expect(partAt(lineAt(tester, 0.5)), MediaPart.seek);
  });

  testWidgets('a tap on the control, or on the rest of the row, plays, '
      'pauses and goes on; the viewer never opens', (tester) async {
    await pump(tester);
    await tap(tester, controlAt(tester));
    expect(
      playback.stateOf(_id).value,
      isA<MediaPlaybackState$Active>().having(
        (it) => it.phase,
        'phase',
        MediaPlaybackPhase.playing,
      ),
    );
    later();
    await tap(tester, nameAt(tester));
    expect(
      (playback.stateOf(_id).value as MediaPlaybackState$Active).phase,
      MediaPlaybackPhase.paused,
    );
    expect(opened, isEmpty);
    expect(
      [for (final e in diagnostics.whereOp(MediaOp.hit)) e.fields['outcome']],
      [MediaHitOutcome.toggle, MediaHitOutcome.toggle],
    );
    await tester.pumpAndSettle();
  });

  testWidgets('a burst of taps on the control toggles once', (tester) async {
    await pump(tester);
    for (var i = 0; i < 6; i++) {
      await tap(tester, controlAt(tester));
      now += const Duration(milliseconds: 60);
    }
    expect(intents(), ['toggle']);
    later();
    await tap(tester, controlAt(tester));
    expect(intents(), ['toggle', 'toggle']);
    await tester.pumpAndSettle();
  });

  testWidgets('M-05 a tap on the seek line moves the position there; the '
      'track goes on', (tester) async {
    await pump(tester);
    playback.toggle(_id);
    await tester.pumpAndSettle();

    await tap(tester, lineAt(tester, 0.5));

    final seek = playback.intents.last;
    expect(seek.name, 'seek');
    expect(seek.value! as double, closeTo(0.5, 0.01));
    expect(
      (playback.stateOf(_id).value as MediaPlaybackState$Active).phase,
      MediaPlaybackPhase.playing,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('the thumb of the line grows while it is held', (tester) async {
    await pump(tester);
    playback.toggle(_id);
    await tester.pumpAndSettle();
    final bar = find.descendant(
      of: find.byType(MediaSeekBar),
      matching: find.byType(CustomPaint),
    );
    expect(bar, paints..circle(radius: 6));
    final press = await tester.startGesture(lineAt(tester, 0.2));
    await press.moveBy(const Offset(30, 0));
    await press.moveBy(const Offset(10, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(bar, paints..circle(radius: 7));
    await tester.pump(const Duration(milliseconds: 100));
    expect(bar, paints..circle(radius: 8));
    await press.up();
    await tester.pumpAndSettle();
    expect(bar, paints..circle(radius: 6));
  });

  testWidgets("a host's seek that takes no taps leaves the line to the row", (
    tester,
  ) async {
    const base = MessageMediaPolicy.android();
    await pump(
      tester,
      base.copyWith(
        rows: base.rows.copyWith(
          audio: base.rows.audio.copyWith(
            seekLine: const MediaSeekLine(
              seek: MediaRowSeek(reach: MediaSeekReach.active),
            ),
          ),
        ),
      ),
    );
    playback.toggle(_id);
    await tester.pumpAndSettle();
    expect(partAt(lineAt(tester, 0.5)), MediaPart.content);
  });

  testWidgets('where all of the file is needed a tap downloads, then '
      'cancels, and plays once it is here', (tester) async {
    const base = MessageMediaPolicy.android();
    await pump(
      tester,
      base.copyWith(
        rows: base.rows.copyWith(
          audio: base.rows.audio.copyWith(needsWholeFile: true),
        ),
      ),
    );
    producer.attempts.last.awaitingUser();
    await tester.pumpAndSettle();
    final before = producer.attempts.length;
    await tap(tester, nameAt(tester));
    expect(producer.attempts.length, before + 1);
    expect(intents(), isEmpty);

    final loading = producer.attempts.last..transfer(10, 100);
    await tester.pump(const Duration(milliseconds: 500));
    later();
    await tap(tester, controlAt(tester));
    expect(loading.isCancelled, isTrue);
    expect(intents(), isEmpty);

    producer.attempts.last.advance(AssetStage.full);
    await tester.pump(const Duration(milliseconds: 500));
    later();
    await tap(tester, controlAt(tester));
    expect(intents(), ['toggle']);
    await tester.pumpAndSettle();
  });

  testWidgets('a track still streaming plays though its bytes come', (
    tester,
  ) async {
    await pump(tester);
    producer.attempts.last.transfer(10, 100);
    await tester.pump(const Duration(milliseconds: 500));
    await tap(tester, controlAt(tester));
    expect(intents(), ['toggle']);
    expect(producer.attempts.last.isCancelled, isFalse);
    await tester.pumpAndSettle();
  });

  testWidgets('a message whose send failed still plays what is here', (
    tester,
  ) async {
    await pump(
      tester,
      const MessageMediaPolicy.android(),
      MediaSendState.failed,
    );
    await tap(tester, controlAt(tester));
    expect(intents(), ['toggle']);
    await tester.pumpAndSettle();
  });

  testWidgets('in message selection every part toggles the message, and the '
      'control shows no press', (tester) async {
    await pump(tester);
    expect(tester.widget<ChromeInk>(find.byType(ChromeInk)).yieldsTap, isTrue);
    selection.toggle(0);
    await tester.pumpAndSettle();
    expect(tester.widget<ChromeInk>(find.byType(ChromeInk)).yieldsTap, isFalse);
    await tap(tester, controlAt(tester));
    expect(selection.selectedIds, isEmpty);
    expect(playback.intents, isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('a screen reader hears the track, whether it plays and its '
      'time, starts it and moves it', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final node = find.semantics.byLabel(RegExp('Morning, The Larks'));
    expect(node, findsOne);

    tester.semantics.tap(node);
    await tester.pumpAndSettle();
    expect(intents(), ['toggle']);
    expect(node.evaluate().single.value, '0:00 / 3:20');
    expect(node.evaluate().single.flagsCollection.isToggled, Tristate.isTrue);

    tester.semantics.increase(node);
    await tester.pumpAndSettle();
    expect(playback.intents.last.name, 'seek');
    expect(playback.intents.last.value! as double, closeTo(0.05, 0.001));
    expect(node.evaluate().single.value, '0:10 / 3:20');
    handle.dispose();
  });

  testWidgets('a row without a seek line offers no adjustment', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const MessageMediaPolicy.ios());
    playback.toggle(_id);
    await tester.pumpAndSettle();
    final node = find.semantics
        .byLabel(RegExp('Morning'))
        .evaluate()
        .single
        .getSemanticsData();
    expect(node.hasAction(SemanticsAction.increase), isFalse);
    expect(node.hasAction(SemanticsAction.tap), isTrue);
    handle.dispose();
  });
}
