/// A page with the full player's skin on it, for its tests.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../full_player_rig.dart';

/// Builds what is tested over a full player that plays.
typedef FullPlayerTestBuilder =
    Widget Function(BuildContext context, FullPlayerSkinRig rig);

final class FullPlayerSkinRig {
  FullPlayerSkinRig._(this.tester, this.rig, FullPlayerStyle style)
    : style = ValueNotifier(style);

  static Future<FullPlayerSkinRig> pump(
    WidgetTester tester, {
    required FullPlayerTestBuilder builder,
    FullPlayerRig? rig,
    FullPlayerStyle style = FullPlayerStyle.android,
    ChromeThemeData? theme,
    ChromeStrings? strings,
    TextDirection direction = TextDirection.ltr,
    Size size = const Size(360, 800),
    double pixelRatio = 1,
    EdgeInsets padding = EdgeInsets.zero,
    int at = 2,
    Widget Function(Widget child)? above,
  }) async {
    tester.view
      ..physicalSize = size * pixelRatio
      ..devicePixelRatio = pixelRatio
      ..padding = FakeViewPadding(
        top: padding.top * pixelRatio,
        bottom: padding.bottom * pixelRatio,
      )
      ..viewPadding = FakeViewPadding(
        top: padding.top * pixelRatio,
        bottom: padding.bottom * pixelRatio,
      );
    addTearDown(tester.view.reset);
    final full = rig ?? FullPlayerRig();
    addTearDown(full.full.dispose);
    unawaited(full.open(at: at));
    // What the queue is asked for comes.
    await tester.pump(const Duration(milliseconds: 1));
    final self = FullPlayerSkinRig._(tester, full, style);
    addTearDown(self.style.dispose);
    final data =
        theme ?? ChromeThemeData.fromPalette(const ChromePalette.light());
    final page = ChromeStringsScope(
      strings: strings ?? ChromeStringsPresets.english,
      child: ChromeThemeScope.data(
        data: data,
        child: ChromeMotionScope(
          speed: ChromeMotionSpeed.normal,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Directionality(
              textDirection: direction,
              child: ChromeTextRoot(
                child: ColoredBox(
                  color: data.palette.surfaceDim,
                  child: Builder(builder: (context) => builder(context, self)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(above?.call(page) ?? page);
    return self;
  }

  /// The block of controls alone, at the foot of the page.
  static Future<FullPlayerSkinRig> pumpControls(
    WidgetTester tester, {
    FullPlayerRig? rig,
    FullPlayerStyle style = FullPlayerStyle.android,
    FullPlayerSlots slots = const FullPlayerSlots(),
    ChromeThemeData? theme,
    ChromeStrings? strings,
    Size size = const Size(360, 800),
    ValueChanged<Rect>? onCover,
  }) => pump(
    tester,
    rig: rig,
    style: style,
    theme: theme,
    strings: strings,
    size: size,
    builder: (context, rig) => Align(
      alignment: Alignment.bottomCenter,
      child: ListenableBuilder(
        listenable: Listenable.merge([rig.full, rig.style]),
        builder: (context, _) => switch (rig.full.value) {
          final FullPlayerState$Open shown => FullPlayerControls(
            view: FullPlayerView(
              full: rig.full,
              shown: shown,
              style: rig.style.value,
            ),
            slots: slots,
            onCover: onCover,
          ),
          FullPlayerState$Closed() => const SizedBox(),
        },
      ),
    ),
  );

  /// A page that opens the full player at a press on its button, which is
  /// 200 wide under a bar 40 tall.
  static Future<FullPlayerSkinRig> pumpOpener(
    WidgetTester tester, {
    FullPlayerRig? rig,
    FullPlayerStyle style = FullPlayerStyle.android,
    FullPlayerSlots slots = const FullPlayerSlots(),
    ChromeThemeData? theme,
    ChromeStrings? strings,
    TextDirection direction = TextDirection.ltr,
    Size size = const Size(360, 800),
    double pixelRatio = 1,
    EdgeInsets padding = const EdgeInsets.only(top: 24),
    int at = 2,
    Widget Function(Widget child)? above,
    bool opens = true,
    Widget? under,
  }) async {
    final self = await pump(
      tester,
      rig: rig,
      style: style,
      theme: theme,
      strings: strings,
      direction: direction,
      size: size,
      pixelRatio: pixelRatio,
      padding: padding,
      at: at,
      above: above,
      builder: (context, rig) => Stack(
        children: [
          ?under,
          Positioned(
            left: 100,
            top: 0,
            width: 200,
            height: 40,
            child: Builder(
              builder: (context) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                key: openerKey,
                onTap: () {
                  final box = context.findRenderObject()! as RenderBox;
                  rig.didOpen = rig.presenter.open(
                    context,
                    anchor: box.localToGlobal(Offset.zero) & box.size,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
    self.presenter = FullPlayerPresenter(
      full: self.full,
      style: style,
      slots: slots,
    );
    if (opens) await self.open();
    return self;
  }

  static const ValueKey<String> openerKey = ValueKey('opener');

  late FullPlayerPresenter presenter;
  bool? didOpen;

  Future<void> open() async {
    await tester.tap(find.byKey(openerKey));
    await settle();
  }

  /// Lets every motion end; the clock of a track that plays never does.
  Future<void> settle() async {
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Rect get card => tester.getRect(find.byKey(FullPlayerSheet.cardKey));

  /// The numbers of the rows built, from the top.
  List<int> get rowsBuilt => [
    for (final row in tester.widgetList<FullPlayerRow>(
      find.byType(FullPlayerRow),
    ))
      int.parse(row.item.key.id),
  ];

  Finder row(int id) => find.byWidgetPredicate(
    (widget) => widget is FullPlayerRow && widget.item.key.id == '$id',
  );

  final WidgetTester tester;
  final FullPlayerRig rig;
  final ValueNotifier<FullPlayerStyle> style;

  FullPlayerController get full => rig.full;

  static Finder part(FullPlayerPart part) => find.byKey(ValueKey(part));

  /// Where a part is in the block.
  Rect rectOf(FullPlayerPart part) => tester
      .getRect(FullPlayerSkinRig.part(part))
      .shift(-tester.getRect(find.byType(FullPlayerControls)).topLeft);

  /// The words of [finder], in order.
  List<String> wordsIn(Finder finder) => [
    for (final text in tester.widgetList<RichText>(
      find.descendant(of: finder, matching: find.byType(RichText)),
    ))
      text.text.toPlainText(),
  ];
}
