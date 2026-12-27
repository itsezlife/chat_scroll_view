/// The control that says how long a photo or a video stays after it is
/// opened, in the caption of the viewer the picks are looked at in.
library;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import '../page/pages_rig.dart';

const _once = AttachTimer.once();
const _ten = AttachTimer.after(Duration(seconds: 10));

final class _OnceHost extends AttachSheetHost {
  const _OnceHost();

  @override
  List<AttachTimer> get timers => const [_once];
}

void main() {
  final timer = find.byKey(const ValueKey('attach-timer'));
  final hint = find.byKey(const ValueKey('attach-timer-hint'));
  Finder row(String id) =>
      find.byKey(ChromeMenuRow.keyOf('attach-menu-timer-$id'));

  Future<void> run(WidgetTester tester, [int frames = 20]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // The viewer over the item at [index]: 1 is a photo, 3 a video.
  Future<PagesRig> open(
    WidgetTester tester, {
    int index = 1,
    AttachLimits limits = const AttachLimits(),
    AttachSheetPolicy policy = const AttachSheetPolicy.android(),
    AttachSheetHost host = const AttachSheetHost(),
  }) async {
    final library = FakeMediaLibrary(assets: 30);
    final clock = PlaybackClock(ticks: ManualPlaybackTickSource());
    final scope = AssetCacheScope(producer: FakeAssetProducer(), clock: clock);
    addTearDown(() async {
      scope.dispose();
      clock.dispose();
      await library.dispose();
    });
    final rig = await PagesRig.open(
      tester,
      size: const Size(400, 800),
      policy: policy,
      attachPolicy: const AttachPolicy.android(),
      limits: limits,
      host: host,
      wrap: (app) => AssetCacheProvider(scope: scope, child: app),
      pages: [
        GalleryPage.create(
          library: library,
          label: 'Gallery',
          icon: const SizedBox(width: 24, height: 24),
        ),
      ],
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        ValueKey<MediaKey>(
          LibraryKeys.libraryKeyOf(FakeMediaLibrary.assetAt(index)),
        ),
      ),
    );
    await run(tester);
    expect(find.byKey(const ValueKey('attach-viewer-slot')), findsOneWidget);
    return rig;
  }

  Future<void> choose(WidgetTester tester, String id) async {
    await tester.tap(timer);
    await run(tester, 10);
    await tester.tap(row(id));
    await run(tester, 10);
  }

  for (final (name, policy) in const [
    ('android', AttachSheetPolicy.android()),
    ('ios', AttachSheetPolicy.ios()),
  ]) {
    testWidgets('$name: choosing to be viewed once selects the photo shown '
        'and says so over the control', (tester) async {
      final rig = await open(tester, policy: policy);
      expect(tester.getSize(timer), const Size(44, 44));
      expect(rig.selection.isEmpty, isTrue);

      await choose(tester, 'once');

      expect(rig.selection.items.single.timer, _once);
      expect(hint, findsOneWidget);
      final words = ChromeStringsPresets.english.attach.timer.photoOnce;
      expect(find.text(words), findsOneWidget);
      expectChromeText(tester);
      expect(
        tester.getRect(hint).bottom,
        lessThanOrEqualTo(tester.getRect(timer).top),
      );
      // They go by themselves.
      await run(tester, 90);
      expect(hint, findsNothing);
    });
  }

  testWidgets('the menu asks, offers the values and keeping it, and checks '
      'the one in use', (tester) async {
    await open(tester);
    await tester.tap(timer);
    await run(tester, 10);
    final about = find.byKey(const ValueKey('attach-timer-about'));
    expect(about, findsOneWidget);
    expect(
      ChromeThemeScope.paletteOf(tester.element(about)),
      const ChromePalette.dark(),
      reason: 'the menu is of the dark viewer it opens over',
    );
    final tops = [
      for (final id in ['once', '3', '10', '30', 'never'])
        tester.getRect(row(id)).top,
    ];
    expect(tops, [...tops]..sort());
    bool checked(String id) => find
        .descendant(
          of: row(id),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint &&
                '${widget.painter.runtimeType}' == '_CheckPainter',
          ),
        )
        .evaluate()
        .isNotEmpty;
    expect(checked('never'), isTrue);
    expect(checked('once'), isFalse);

    // Pressed again, it closes.
    await tester.tapAt(tester.getCenter(timer));
    await run(tester, 10);
    expect(row('once'), findsNothing);
  });

  testWidgets(
    'a change of mind takes it off; the same value again is nothing',
    (tester) async {
      final rig = await open(tester);
      await choose(tester, '10');
      expect(rig.selection.items.single.timer, _ten);
      expect(find.text('10'), findsOneWidget);
      await run(tester, 90);

      await choose(tester, '10');
      expect(rig.selection.items.single.timer, _ten);
      expect(hint, findsNothing);

      await choose(tester, 'never');
      expect(rig.selection.items.single.timer, isNull);
      expect(
        find.text(ChromeStringsPresets.english.attach.timer.photoKept),
        findsOneWidget,
      );
    },
  );

  testWidgets('of a video it speaks of a video', (tester) async {
    await open(tester, index: 3);
    await choose(tester, 'once');
    expect(
      find.text(ChromeStringsPresets.english.attach.timer.videoOnce),
      findsOneWidget,
    );
  });

  testWidgets('the host says which values there are', (tester) async {
    await open(tester, host: const _OnceHost());
    await tester.tap(timer);
    await run(tester, 10);
    expect(row('once'), findsOneWidget);
    expect(row('never'), findsOneWidget);
    expect(row('10'), findsNothing);
  });

  testWidgets('a burst of presses opens one menu', (tester) async {
    await open(tester);
    final at = tester.getCenter(timer);
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(at);
    }
    await run(tester, 10);
    expect(row('once').evaluate().length, lessThanOrEqualTo(1));
    if (row('once').evaluate().isNotEmpty) {
      await tester.tap(row('once'));
      await run(tester, 10);
    }
    expect(row('once'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a chat that takes no timers has none', (tester) async {
    await open(tester, limits: const AttachLimits(timerAllowed: false));
    expect(timer, findsNothing);
  });

  testWidgets('it gives way while the caption is typed in', (tester) async {
    await open(tester);
    expect(timer, findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('attach-viewer-slot')),
        matching: find.byKey(const ValueKey('attach-caption')),
      ),
    );
    await run(tester, 10);
    expect(timer, findsNothing);
  });
}
