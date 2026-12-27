/// A photo or a video that goes after it is opened, in its row before that:
/// covered whatever its message says, told by a disc and a corner over the
/// cover, and never playing.
///
/// | | Middle | Corner |
/// | --- | --- | --- |
/// | waits for the reader | download | once: a mark; so many seconds: their count |
/// | comes, or is sent | cancel | the same |
/// | here | a flame | the same |
/// | here, own words | a flame | the same |
///
/// **Seam:** `MessageMediaView` over a `ContentAssetScope` whose media
/// producer is a `FakeAssetProducer` and whose transfers are tracked.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show MediaItemFixtures;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;

import '../support/media_scopes.dart';

void main() {
  late FakeAssetProducer producer;
  late FakeTrackedTransfers tracked;
  late ContentAssetScope scope;

  setUp(() {
    producer = FakeAssetProducer();
    tracked = FakeTrackedTransfers();
    scope = ContentAssetScope.withMedia(producer: producer, tracked: tracked);
    addTearDown(scope.dispose);
  });

  Future<void> show(
    WidgetTester tester,
    MediaItem item, {
    MessageMediaPolicy policy = const MessageMediaPolicy.android(),
    AssetTransfer? transfer,
  }) async {
    final layout = policy.layout(
      MediaLayoutInput(
        text: MediaScopes.text,
        items: [item],
        availableWidth: 300,
        displaySize: const Size(300, 640),
      ),
    );
    await tester.pumpWidget(
      MediaScopes.wrap(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ContentAssetProvider(
            scope: scope,
            child: Align(
              alignment: Alignment.topLeft,
              child: MessageMediaView(
                layout: layout,
                items: [item],
                policy: policy,
              ),
            ),
          ),
        ),
      ),
    );
    for (final attempt in [...producer.attempts]) {
      transfer == null
          ? attempt.advance(AssetStage.full)
          : attempt.advance(AssetStage.placeholder);
    }
    if (transfer != null) tracked.drive(item.descriptor.key.mediaKey, transfer);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Finder icon(ChromeIconId id) =>
      find.byWidgetPredicate((it) => it is ChromeIcon && it.id == id);

  final families = {
    'android': const MessageMediaPolicy.android(),
    'ios': const MessageMediaPolicy.ios(),
    'desktop': const MessageMediaPolicy.desktop(),
  };

  for (final MapEntry(key: name, value: policy) in families.entries) {
    testWidgets('$name: a photo opened once is covered, under a flame', (
      tester,
    ) async {
      final item = MediaItemFixtures.photo(lifetime: MediaLifetime.once);
      await show(tester, item, policy: policy);
      expect(find.byType(MediaSpoilerCover), findsOneWidget);
      expect(icon(ChromeIconId.flame), findsOneWidget);
      expect(find.byType(MediaOptionsDots), findsNothing);
      // The mark is in the corner, or small on the disc.
      final cell = tester.getRect(find.byType(MessageMediaView));
      final flame = tester.getRect(icon(ChromeIconId.flame));
      expect((flame.center - cell.center).distance, lessThan(1));
      final mark = tester.getRect(icon(ChromeIconId.viewOnce));
      if (name == 'desktop') {
        expect(mark.center.dx, greaterThan(flame.center.dx));
        expect(mark.center.dy, greaterThan(flame.center.dy));
        expect((mark.center - flame.center).distance, lessThan(30));
      } else {
        expect(
          cell.topLeft & const Size(40, 30),
          predicate<Rect>((it) {
            return it.contains(mark.center);
          }),
        );
      }
    });

    testWidgets('$name: a video that stays 10 seconds says so and does not '
        'play', (tester) async {
      final item = MediaItemFixtures.video(
        lifetime: const MediaLifetime.seconds(10),
      );
      await show(tester, item, policy: policy);
      expect(find.byType(MediaSpoilerCover), findsOneWidget);
      expect(find.text('10s'), findsOneWidget);
      expect(find.byType(MediaBadge), findsNothing);
      expect(icon(ChromeIconId.flame), findsOneWidget);
      expect(icon(ChromeIconId.viewOnce), findsNothing);
      expect(find.byType(MediaOptionsDots), findsNothing);
      expect(
        tester
            .widgetList<ContentAssetView>(find.byType(ContentAssetView))
            .any((view) => view.preset.profile.animate),
        isFalse,
      );
    });
  }

  for (final (name, transfer, label) in [
    ('waits', const AssetTransfer.awaitingUser(), 'Download'),
    ('comes', const AssetTransfer.receiving(30, 100), 'Cancel download'),
    ('is sent', const AssetTransfer.sending(10, 100), 'Cancel upload'),
  ]) {
    testWidgets('while it $name the control is over the cover', (tester) async {
      final item = MediaItemFixtures.photo(lifetime: MediaLifetime.once);
      await show(tester, item, transfer: transfer);
      expect(icon(ChromeIconId.flame), findsNothing);
      final control = tester.widget<MediaStatusControl>(
        find.byType(MediaStatusControl),
      );
      expect(
        const MediaStatusStrings().labelOf(
          AssetLoadState.of(control.binding!).status(),
        ),
        label,
      );
      // The cover is under it: it comes first in the tree's paint order.
      final order = tester.allElements.map((it) => it.widget).toList();
      expect(
        order.indexWhere((it) => it is MediaStatusControl),
        greaterThan(order.indexWhere((it) => it is MediaSpoilerCover)),
      );
      expect(icon(ChromeIconId.viewOnce), findsOneWidget);
    });
  }

  testWidgets('a picture that stays is as it was', (tester) async {
    await show(tester, MediaItemFixtures.photo());
    expect(find.byType(MediaSpoilerCover), findsNothing);
    expect(icon(ChromeIconId.flame), findsNothing);
  });

  testWidgets('a screen reader hears what it is', (tester) async {
    final handle = tester.ensureSemantics();
    await show(tester, MediaItemFixtures.photo(lifetime: MediaLifetime.once));
    expect(find.semantics.byLabel(RegExp('^Self-destructing photo')), findsOne);
    handle.dispose();
  });
}
