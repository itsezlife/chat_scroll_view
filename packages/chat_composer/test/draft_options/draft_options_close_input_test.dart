/// The screen under the draft options overlay takes a tap on the first frame
/// after the overlay's close has settled: nothing of it (its scrim, its
/// overlay entry) outlives its close, on any presentation.
///
/// **Seam:** `DraftOptionsController` opened directly under the composer's
/// scopes over a page that counts its taps, closed by a press outside and
/// by its session's apply; the close has settled once its reported close
/// motion and its scrim's fades have run.
library;

import 'dart:math' as math;

import 'package:chat_composer/chat_composer.dart';
import 'package:chat_composer/testing.dart';
import 'package:content_model/content_model.dart' hide RichText;
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/composer_harness.dart';

final _url = Uri.parse('https://news.example/story?id=7');
final _initial = DraftLinkPart(options: LinkPreviewOptions(url: _url));
final _loaded = LinkPreviewState.loaded(
  LinkPreview(url: _url, siteName: 'Example News', title: 'A story'),
);

// Off the overlay's card on every presentation.
const _outside = Offset(4, 4);

void main() {
  const frame = Duration(microseconds: 16667);
  late RecordingDiagnostics diagnostics;
  late ManualComposerClock clock;
  late int taps;

  setUp(() {
    diagnostics = RecordingDiagnostics.install();
    clock = ManualComposerClock(DateTime(2026, 11, 30));
    taps = 0;
  });

  Future<DraftOptionsController> open(
    WidgetTester tester,
    DraftOptionsOverlayPolicy policy,
  ) async {
    final controller = DraftOptionsController(
      policy: policy,
      host: RecordingDraftOptionsHost(),
      bubbleBuilder: FakeDraftBubbleBuilder().call,
      clock: clock,
    );
    addTearDown(controller.dispose);
    late BuildContext context;
    await tester.pumpWidget(
      composerHarness(
        Builder(
          builder: (inner) {
            context = inner;
            return const SizedBox(height: 40);
          },
        ),
        behind: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
        ),
      ),
    );
    expect(controller.open(context, value: _initial, page: _loaded), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(DraftOptionsOverlay), findsOneWidget);
    clock.advance(DraftOptionsPolicy.openGuard);
    return controller;
  }

  /// Pumps the close through its motion and its scrim's fades, then one
  /// frame, and taps the page.
  Future<void> expectTapAfterClose(
    WidgetTester tester,
    DraftOptionsOverlayPolicy policy,
  ) async {
    await tester.pump();
    final motion = diagnostics
        .whereOp(OverlayOp.motion)
        .where((event) => event.fields['phase'] == 'close')
        .map((event) => event.fields['durationMs']! as int)
        .fold(0, math.max);
    final scrim = policy.scrim;
    final settle = [
      Duration(milliseconds: motion),
      scrim.dimFade.duration,
      scrim.stillFade.duration,
    ].reduce((a, b) => a > b ? a : b);
    await tester.pump(settle);
    await tester.pump(frame);
    await tester.tapAt(_outside);
    expect(taps, 1, reason: 'the tap reached the page');
    expect(find.byType(DraftOptionsOverlay), findsNothing);
  }

  for (final policy in const <DraftOptionsOverlayPolicy>[
    DraftOptionsPolicy$Android(),
    DraftOptionsPolicy$IOS(),
    DraftOptionsPolicy$Desktop(),
  ]) {
    group(policy.presentation.name, () {
      testWidgets('closed by a press outside', (tester) async {
        await open(tester, policy);
        await tester.tapAt(_outside);
        expect(taps, 0, reason: 'the scrim took the press');
        await expectTapAfterClose(tester, policy);
      });

      testWidgets('closed by apply', (tester) async {
        final controller = await open(tester, policy);
        controller.session!.apply();
        await expectTapAfterClose(tester, policy);
      });
    });
  }
}
