/// A round video's bubble and its place in the row, on the media's clock.
///
/// **Seam:** `MediaRowRoom` and `MediaBubbleBox` around a
/// `MessageMediaBubbleLayout` over a `ContentAssetScope` with a
/// `FakeAssetProducer`.
library;

import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;

import '../support/media_scopes.dart';

const _id = MediaItemId('round');
const _android = MessageMediaPolicy.android();
const _header = Key('header');
const _fill = Color(0xFFFF0000);

void main() {
  late ContentAssetScope scope;

  setUp(() {
    scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    addTearDown(scope.dispose);
  });

  Future<void> pump(
    WidgetTester tester, {
    bool playing = false,
    bool open = false,
    MessageMediaPolicy? of,
    MediaHeaderPlace? header,
    TextDirection direction = TextDirection.ltr,
  }) async {
    final policy = of ?? _android;
    final items = [MediaItemFixtures.round()];
    final input = MediaLayoutInput(
      text: MediaScopes.text,
      items: items,
      availableWidth: 360,
      displaySize: const Size(360, 640),
      gutter: 40,
      growthWidth: 332,
      playing: {if (playing) _id},
      transcripts: {
        if (open)
          _id: const MediaTranscript(
            text: MediaTranscriptText.heard('some words'),
          ),
      },
    );
    await tester.pumpWidget(
      MediaScopes.wrap(
        Directionality(
          textDirection: direction,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: ContentAssetProvider(
              scope: scope,
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: SizedBox(
                  width: 336,
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    heightFactor: 1,
                    child: MediaRowRoom(
                      gutter: 40,
                      child: MediaBubbleBox(
                        decoration: const BoxDecoration(color: _fill),
                        child: MessageMediaBubbleLayout(
                          layout: policy.layout(input),
                          items: items,
                          policy: policy,
                          composition: const MediaBubbleComposition(),
                          header: const SizedBox(key: _header, height: 10),
                          headerPlace:
                              header ??
                              policy.bubbleOf(input, hasCaption: false).header,
                        ),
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
  }

  RenderMediaBubbleBox box(WidgetTester tester) =>
      tester.renderObject(find.byType(MediaBubbleBox));
  Rect bubble(WidgetTester tester) =>
      tester.getRect(find.byType(MediaBubbleBox));

  testWidgets('it knows where its media is, under a name too', (tester) async {
    await pump(tester, open: true, header: MediaHeaderPlace.inBubble);
    await tester.pump(const Duration(seconds: 1));
    final media = tester.getRect(find.byType(MessageMediaView));
    expect(
      box(tester).mediaRect!.shift(bubble(tester).topLeft),
      rectMoreOrLessEquals(media),
    );
    expect(
      box(tester).mediaRect!.top,
      greaterThanOrEqualTo(tester.getSize(find.byKey(_header)).height),
    );

    await tester.pumpWidget(
      const MediaBubbleBox(
        decoration: BoxDecoration(),
        child: SizedBox(height: 10),
      ),
    );
    expect(box(tester).mediaRect, isNull);
  });

  testWidgets('the bubble comes and goes with the transcript', (tester) async {
    await pump(tester);
    expect(box(tester).opacity, 0);
    expect(find.byType(MediaBubbleBox), isNot(paints..rect(color: _fill)));

    await pump(tester, open: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(box(tester).opacity, inExclusiveRange(0, 1));
    await tester.pump(const Duration(seconds: 1));
    expect(box(tester).opacity, 1);
    expect(find.byType(MediaBubbleBox), paints..rect(color: _fill));
  });

  testWidgets('it stands after the gutter and grows into it', (tester) async {
    await pump(tester);
    expect(bubble(tester).left, 40);

    await pump(tester, playing: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(bubble(tester).left, inExclusiveRange(0, 40));
    await tester.pump(const Duration(seconds: 1));
    expect(bubble(tester), const Rect.fromLTWH(0, 0, 336, 336));

    await pump(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(bubble(tester).left, 40);
  });

  testWidgets('from the right the gutter is at the right', (tester) async {
    await pump(tester, direction: TextDirection.rtl);
    final right = tester.getRect(find.byType(MediaRowRoom)).right;
    expect(right - bubble(tester).right, 40);
  });

  testWidgets('a policy says whether the header shows beside it', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byKey(_header), findsNothing);
    final web = MessageMediaPolicy.web();
    await pump(tester, of: web);
    await tester.pump(const Duration(seconds: 1));
    final circle = tester.getRect(find.byKey(const ValueKey(_id)));
    expect(tester.getRect(find.byKey(_header)).left, greaterThan(circle.right));
  });
}
