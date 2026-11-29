/// The draft options overlay is a surface of its own: it covers the chat
/// with its scrim, so the host's layer (its feedback host) goes over it,
/// once, and leaves as the overlay starts to close.
///
/// **Seam:** `DraftOptionsController` opened under a recording
/// [ChromeSurfaceLayer], with a `RecordingDraftOptionsHost` and a
/// `FakeDraftBubbleBuilder`.
library;

import 'package:chat_composer/chat_composer.dart';
import 'package:chat_composer/testing.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' as model show RichText;
import 'package:content_model/content_model.dart' hide RichText;
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/composer_harness.dart';

final _url = Uri.parse('https://news.example/story?id=7');

void main() {
  setUp(RecordingDiagnostics.install);

  for (final policy in const <DraftOptionsOverlayPolicy>[
    DraftOptionsPolicy$Desktop(),
    DraftOptionsPolicy$Android(),
  ]) {
    testWidgets('${policy.runtimeType}: the overlay gets the layer once, as '
        'a surface with no route, which starts to close with the overlay', (
      tester,
    ) async {
      final built = <ChromeSurface>[];
      final clock = ManualComposerClock(DateTime(2026, 11, 28));
      final controller = DraftOptionsController(
        policy: policy,
        host: RecordingDraftOptionsHost(),
        bubbleBuilder: FakeDraftBubbleBuilder().call,
        clock: clock,
        correlation: () => const ChatCorrelation(chatId: 'chat-1'),
      );
      addTearDown(controller.dispose);
      late BuildContext context;
      await tester.pumpWidget(
        ChromeSurfaceLayer(
          builder: (context, surface, child) {
            built.add(surface);
            return child;
          },
          child: composerHarness(
            Builder(
              builder: (c) {
                context = c;
                return const SizedBox(height: 40);
              },
            ),
          ),
        ),
      );
      controller.open(
        context,
        value: DraftLinkPart(options: LinkPreviewOptions(url: _url)),
        page: LinkPreviewState.loaded(
          LinkPreview(url: _url, siteName: 'Example News', title: 'A story'),
        ),
        text: const model.RichText.plain('Read this'),
        links: [_url],
      );
      await tester.pumpAndSettle();
      clock.advance(DraftOptionsPolicy.openGuard);

      expect(built.toSet(), hasLength(1));
      final surface = built.single;
      expect(surface.route, isNull);
      expect(surface.closing.value, isFalse);

      // A press outside closes it on every presentation.
      await tester.tapAt(const Offset(4, 4));
      expect(surface.closing.value, isTrue, reason: 'as the leave starts');
      await tester.pumpAndSettle();
      expect(built.toSet(), hasLength(1), reason: 'no second surface');
    });
  }
}
