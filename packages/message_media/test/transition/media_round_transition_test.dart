/// A round video on the message's transition clock: its growth, its way to
/// the row of its transcript and back, its way out, and what the clock and
/// the bubble hand on to the view.
///
/// **Seam:** `MessageMediaTransition` over fakes, frame by frame.
library;

import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;

import '../support/media_scopes.dart';

const _id = MediaItemId('round');
const _policy = MessageMediaPolicy.android();
const _loopKey = ValueKey('round-loop');
const _heard = MediaTranscript(text: MediaTranscriptText.heard('some words'));

MediaLayout _laid({
  List<MediaItem>? items,
  bool playing = false,
  bool outgoing = false,
  double width = 300,
  Size? window,
  MediaTranscript? transcript,
}) => _policy.layout(
  MediaLayoutInput(
    text: MediaScopes.text,
    items: items ?? [MediaItemFixtures.round()],
    availableWidth: width,
    displaySize: window,
    isOutgoing: outgoing,
    playing: {if (playing) _id},
    transcripts: {_id: ?transcript},
  ),
);

void main() {
  late ContentAssetScope scope;
  late FakeMediaItemPlayback playback;
  setUp(() {
    scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    playback = FakeMediaItemPlayback();
    addTearDown(scope.dispose);
    addTearDown(playback.dispose);
  });

  Widget host(Widget child) => MediaScopes.wrap(
    MaterialApp(
      home: ContentAssetProvider(
        scope: scope,
        child: MediaItemPlaybackScope(
          playback: playback,
          child: Scaffold(
            body: Align(alignment: Alignment.topRight, child: child),
          ),
        ),
      ),
    ),
  );

  Widget moving(MediaLayout layout, {List<MediaItem>? items}) => host(
    MessageMediaTransition(
      layout: layout,
      items: items ?? [MediaItemFixtures.round()],
      policy: _policy,
      isOutgoing: true,
      contentOpened: false,
      onPlaybackRefused: (_, _) {},
      onSpeedMenu: (_, _) {},
    ),
  );

  Rect loop(WidgetTester tester) => tester.getRect(find.byKey(_loopKey));

  testWidgets('V-42, P-53: it grows with its far side still, and its picture '
      'keeps its element', (tester) async {
    await tester.pumpWidget(moving(_laid(outgoing: true)));
    final from = loop(tester);
    final element = tester.element(find.byKey(_loopKey));
    await tester.pumpWidget(moving(_laid(outgoing: true, playing: true)));
    var last = from.width;
    for (var at = 0; at < 14; at++) {
      await tester.pump(const Duration(milliseconds: 20));
      final now = loop(tester);
      expect(now.right, moreOrLessEquals(from.right, epsilon: .01));
      expect(now.width, moreOrLessEquals(now.height, epsilon: .01));
      expect(now.width, greaterThanOrEqualTo(last));
      last = now.width;
    }
    expect(last, 272);
    expect(tester.element(find.byKey(_loopKey)), same(element));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('V-53: its picture goes into the disc as the transcript opens, '
      'and back', (tester) async {
    await tester.pumpWidget(moving(_laid(transcript: const MediaTranscript())));
    final element = tester.element(find.byKey(_loopKey));
    final circle = loop(tester).width;
    for (final (to, end) in [
      (_heard, 44.0),
      (const MediaTranscript(), circle),
    ]) {
      await tester.pumpWidget(moving(_laid(transcript: to)));
      await tester.pump(const Duration(milliseconds: 60));
      expect(loop(tester).width, inExclusiveRange(44, circle));
      expect(find.byType(MediaVoiceRowCell), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(loop(tester).width, moreOrLessEquals(end, epsilon: .01));
      expect(tester.element(find.byKey(_loopKey)), same(element));
    }
    expect(find.byType(MediaVoiceRowCell), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  for (final outgoing in [true, false]) {
    testWidgets('the circle and its time stand still as the transcribe button '
        'comes and goes, which fades (outgoing: $outgoing)', (tester) async {
      Widget row(MediaTranscript? transcript) => host(
        Align(
          alignment: outgoing ? Alignment.topRight : Alignment.topLeft,
          child: MessageMediaTransition(
            layout: _laid(outgoing: outgoing, transcript: transcript),
            items: [MediaItemFixtures.round()],
            policy: _policy,
            isOutgoing: outgoing,
          ),
        ),
      );
      double shown() => tester
          .widgetList<Opacity>(
            find.ancestor(
              of: find.byType(MediaTranscriptGlyph),
              matching: find.byType(Opacity),
            ),
          )
          .fold(1, (all, it) => all * it.opacity);

      await tester.pumpWidget(row(null));
      final circle = loop(tester);
      final time = tester.getRect(find.byType(MediaRoundClock));
      for (final (to, end) in [(const MediaTranscript(), 1.0), (null, 0.0)]) {
        await tester.pumpWidget(row(to));
        final seen = <double>[];
        for (var at = 0; at < 30; at++) {
          expect(
            loop(tester),
            rectMoreOrLessEquals(circle, epsilon: .01),
            reason: 'frame $at',
          );
          expect(
            tester.getRect(find.byType(MediaRoundClock)),
            rectMoreOrLessEquals(time, epsilon: .01),
            reason: 'frame $at',
          );
          seen.add(
            find.byType(MediaTranscriptGlyph).evaluate().isEmpty ? 0 : shown(),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(seen.last, end);
        expect(seen.where((it) => it > 0 && it < 1).length, greaterThan(5));
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('a transcribe button takes nothing off the circle in a narrow row', () {
    MediaBlock$Round round(MediaTranscript? transcript) =>
        _laid(
              width: 190,
              window: const Size(400, 800),
              transcript: transcript,
            ).blocks.single
            as MediaBlock$Round;
    expect(
      round(const MediaTranscript()).circle.width,
      round(null).circle.width,
    );
  });

  testWidgets('one that leaves its message goes as the circle it was', (
    tester,
  ) async {
    final items = [
      MediaItemFixtures.round(),
      MediaItemFixtures.round(id: 'other'),
    ];
    await tester.pumpWidget(moving(_laid(items: items), items: items));
    final rest = [items.last];
    await tester.pumpWidget(moving(_laid(items: rest), items: rest));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(MediaRoundCell), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(MediaRoundCell), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the clock and the bubble hand on what a row that plays needs', (
    tester,
  ) async {
    void check() {
      final view = tester.widget<MessageMediaView>(
        find.byType(MessageMediaView),
      );
      expect(view.isOutgoing, isTrue);
      expect(view.contentOpened, isFalse);
      expect(view.onPlaybackRefused, isNotNull);
      expect(view.onSpeedMenu, isNotNull);
    }

    await tester.pumpWidget(moving(_laid()));
    check();
    final items = [MediaItemFixtures.round()];
    const composition = MediaBubbleComposition(hasCaption: false);
    await tester.pumpWidget(
      host(
        MessageMediaBubbleLayout(
          layout: _laid(items: items),
          items: items,
          policy: _policy,
          composition: composition,
          isOutgoing: true,
          contentOpened: false,
          onPlaybackRefused: (_, _) {},
          onSpeedMenu: (_, _) {},
        ),
      ),
    );
    check();
    await tester.pumpWidget(const SizedBox());
  });
}
