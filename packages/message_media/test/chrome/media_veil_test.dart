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
/// | opened, its time runs | a flame in a ring that burns down | the seconds left |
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
    MediaRunningCountdown? countdown,
    MessageMediaState? state,
    bool loads = true,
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
              child: switch ((
                state,
                MessageMediaView(
                  layout: layout,
                  items: [item],
                  policy: policy,
                  countdown: countdown,
                ),
              )) {
                (final state?, final view) => MessageMediaStateScope(
                  state: state,
                  child: view,
                ),
                (null, final view) => view,
              },
            ),
          ),
        ),
      ),
    );
    if (!loads) return;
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
          (cell.topLeft & const Size(40, 30)).contains(mark.center),
          isTrue,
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

  group('its viewer has it', () {
    final item = MediaItemFixtures.photo(lifetime: MediaLifetime.once);

    double controls(WidgetTester tester) =>
        MediaControlsScope.of(tester.element(find.byType(MediaVeilDisc))).value;

    testWidgets('what it brought back with the picture stands at once', (
      tester,
    ) async {
      final state = MessageMediaState();
      addTearDown(state.dispose);
      await show(tester, item, state: state);
      for (final landed in [true, false]) {
        state.setViewerCovered(item.id, covered: true);
        await tester.pump();
        expect(controls(tester), 0);
        state.setViewerCovered(item.id, covered: false, landed: landed);
        await tester.pump();
        expect(controls(tester), landed ? 1 : 0);
        await tester.pump(const Duration(milliseconds: 500));
        expect(controls(tester), 1);
      }
    });

    testWidgets('the cover holds what it shows until it is back', (
      tester,
    ) async {
      final state = MessageMediaState();
      addTearDown(state.dispose);
      await show(tester, item, state: state, loads: false);
      ContentAssetView copy() => tester.widget(
        find.descendant(
          of: find.byType(MediaSpoilerCover),
          matching: find.byType(ContentAssetView),
        ),
      );
      expect(copy().holdsWhileTickersOff, isFalse);
      state.setViewerHidden(item.id, hidden: true);
      await tester.pump();
      expect(copy().holdsWhileTickersOff, isTrue);
      state.setViewerHidden(item.id, hidden: false);
      await tester.pump();
      expect(copy().holdsWhileTickersOff, isFalse);
    });
  });

  group('a surface that flies it offers its fade', () {
    final item = MediaItemFixtures.photo(lifetime: MediaLifetime.once);

    Future<MediaCoverFade> fly(
      WidgetTester tester,
      MessageMediaPolicy policy,
    ) async {
      await show(tester, item, policy: policy);
      final rest = MediaPictureRest.of(
        tester
            .widget<MessageMediaView>(find.byType(MessageMediaView))
            .dataOf(item.id),
      )!;
      final fade = MediaCoverFade(const AlwaysStoppedAnimation(0.25));
      await tester.pumpWidget(
        MediaScopes.wrap(
          Directionality(
            textDirection: TextDirection.ltr,
            child: ContentAssetProvider(
              scope: scope,
              child: Center(
                child: SizedBox.fromSize(
                  size: rest.size,
                  child: MediaCoverFadeScope(fade: fade, child: rest.veil),
                ),
              ),
            ),
          ),
        ),
      );
      return fade;
    }

    testWidgets('the cover takes it: all of it is drawn at it', (tester) async {
      final fade = await fly(tester, const MessageMediaPolicy.android());
      expect(fade.isTaken, isTrue);
      expect(
        tester
            .widget<MediaBakedBlur>(find.byType(MediaBakedBlur))
            .opacity
            .value,
        0.25,
      );
      expect(
        tester
            .widget<MediaSpoilerParticles>(find.byType(MediaSpoilerParticles))
            .opacity
            .value,
        0.25,
      );
    });

    testWidgets('one of the host with something beside the cover leaves it', (
      tester,
    ) async {
      const policy = MessageMediaPolicy.android();
      final fade = await fly(
        tester,
        policy.copyWith(
          chrome: policy.chrome.copyWith(
            spoiler: (context, data) => Stack(
              children: [
                MediaSpoilerCover.builder(context, data),
                const SizedBox.square(dimension: 10),
              ],
            ),
          ),
        ),
      );
      expect(fade.isTaken, isFalse);
      expect(
        tester
            .widget<MediaBakedBlur>(find.byType(MediaBakedBlur))
            .opacity
            .value,
        1,
      );
    });
  });

  group('its time runs', () {
    final opened = DateTime.utc(2026, 5, 4, 12);
    const lifetime = MediaLifetime.seconds(10);
    final countdown = MediaCountdown.of(lifetime, openedAt: opened)!;
    late DateTime now;
    DateTime clock() => now;

    double? shown(WidgetTester tester) => tester
        .widgetList<MediaCountdownRing>(find.byType(MediaCountdownRing))
        .map((it) => it.running?.countdown.shareAt(now))
        .firstOrNull;

    for (final MapEntry(key: name, value: policy) in families.entries) {
      testWidgets('$name: a ring burns down around the flame and the corner '
          'counts', (tester) async {
        now = opened.add(const Duration(milliseconds: 2500));
        final item = MediaItemFixtures.photo(lifetime: lifetime);
        await show(
          tester,
          item,
          policy: policy,
          countdown: (countdown: countdown, now: clock),
        );
        expect(shown(tester), 0.75);
        expect(icon(ChromeIconId.flame), findsOneWidget);
        expect(find.text('8s'), findsOneWidget);
        expect(
          icon(ChromeIconId.play),
          name == 'desktop' ? findsNothing : findsOneWidget,
        );
        now = opened.add(const Duration(milliseconds: 7100));
        await tester.pump(const Duration(milliseconds: 4600));
        expect(find.text('3s'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('before it was opened there is no ring', (tester) async {
      await show(tester, MediaItemFixtures.photo(lifetime: lifetime));
      expect(find.byType(MediaCountdownRing), findsNothing);
      expect(find.text('10s'), findsOneWidget);
    });
  });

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
