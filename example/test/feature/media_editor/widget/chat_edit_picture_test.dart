/// The picture of an edited message on the composer's bar, hidden.
///
/// **Seam:** `ChatEditPicture.of` over a content scope, by the frames asked
/// for.
library;

import 'package:chat_scroll_view_example/src/feature/media_editor/widget/chat_edit_picture.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/testing.dart' show MediaItemFixtures;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show PlaybackPauseLayer;
import 'package:mpx_core/testing.dart' show FakeAssetProducer;

void main() {
  testWidgets('a hidden one moves with the chat, and stands still as the chat '
      'does', (tester) async {
    final scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    addTearDown(scope.dispose);
    final media = ChatEditPicture.of(
      MediaItemFixtures.photo(id: 'a', spoiler: true),
      side: 36,
      label: 'Edit',
    )!;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ContentAssetProvider(
          scope: scope,
          child: Center(
            child: SizedBox.square(
              dimension: 36,
              child: Builder(builder: media.veil!),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(MediaSpoilerVeil), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue);

    scope.clock.setPaused(PlaybackPauseLayer.overlayShown, paused: true);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
