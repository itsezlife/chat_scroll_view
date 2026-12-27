/// A chat page with one view-once message on it, for the surface's tests.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' hide RichText;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_core/testing.dart' show FakeAssetProducer;

import '../view_once_rig.dart';

final class ViewOnceSkinRig {
  ViewOnceSkinRig._(this.tester, this.once, this.request);

  static const Size window = Size(400, 800);
  static const Key bubble = ValueKey('bubble');
  static const Key messageOnSurface = ValueKey('message-on-surface');

  /// Mounts the page; [open] opens the surface over it.
  static Future<ViewOnceSkinRig> pump(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.android,
    ViewOnceStyle? style,
    ViewOncePolicy? policy,
    ViewOnceSlots slots = const ViewOnceSlots(),
    bool isRound = false,
    bool isIncoming = true,
    bool isDark = false,
    bool hasSource = true,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    TextDirection direction = TextDirection.ltr,
    double pixelRatio = 1,
    ChromeStrings? strings,
    double top = 560,
    String timeLabel = '',
    bool autoFirstFrame = true,
  }) async {
    tester.view
      ..physicalSize = window * pixelRatio
      ..devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
    final once = ViewOnceRig(
      policy: policy ?? ViewOncePolicy.of(platform),
      autoFirstFrame: autoFirstFrame,
    );
    addTearDown(once.once.dispose);
    final request = ViewOnceRig.request(
      isRound: isRound,
      isIncoming: isIncoming,
      timeLabel: timeLabel,
      waveform: Waveform.fromPeaks([
        for (var i = 0; i < 100; i++)
          (15 + 14 * math.sin(i / 3) * math.cos(i / 11)).round(),
      ]),
    );
    final rig = ViewOnceSkinRig._(tester, once, request)
      ..style = style ?? ViewOnceStyle.of(platform)
      ..slots = slots
      .._policy = switch (platform) {
        SoundPlatform.android => const MessageMediaPolicy.android(),
        SoundPlatform.ios => const MessageMediaPolicy.ios(),
        _ => const MessageMediaPolicy.desktop(),
      }
      .._top = top;
    addTearDown(rig._assets.dispose);
    addTearDown(rig.field.dispose);
    final palette = isDark
        ? const ChromePalette.dark()
        : const ChromePalette.light();
    final page = MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: rig.navigator,
      builder: (context, child) => Directionality(
        textDirection: direction,
        child: hasSource ? BackdropSnapshotSource(child: child!) : child!,
      ),
      home: Material(child: ChromeTextRoot(child: rig._page(palette))),
    );
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: strings ?? ChromeStringsPresets.english,
        child: ChromeThemeScope(
          palette: palette,
          child: ChromeMotionScope(
            speed: speed,
            child: ContentAssetProvider(scope: rig._assets, child: page),
          ),
        ),
      ),
    );
    await tester.pump();
    return rig;
  }

  final WidgetTester tester;
  final ViewOnceRig once;
  final ViewOnceRequest request;
  final GlobalKey<NavigatorState> navigator = GlobalKey();
  final FocusNode field = FocusNode();
  final GlobalKey _row = GlobalKey();
  final GlobalKey _chat = GlobalKey();
  final List<ViewOnceRefusal> refused = [];
  final ContentAssetScope _assets = ContentAssetScope.withMedia(
    producer: FakeAssetProducer(),
  );
  late ViewOnceStyle style;
  late ViewOnceSlots slots;
  late MessageMediaPolicy _policy;
  late double _top;
  late StateSetter _setPage;

  /// How often the chat beside the message was tapped.
  int behind = 0;

  /// Whether the row is in the chat.
  bool hasRow = true;

  /// Scrolls the row to [top].
  void moveRow(double top) => _setPage(() => _top = top);

  void removeRow() => _setPage(() => hasRow = false);

  Widget _page(ChromePalette palette) => StatefulBuilder(
    builder: (context, setState) {
      _setPage = setState;
      return ColoredBox(
        color: palette.surfaceDim,
        child: Stack(
          children: [
            Positioned.fill(
              top: 60,
              bottom: 50,
              key: _chat,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => behind++,
                child: CustomPaint(painter: _Lines(palette.accent)),
              ),
            ),
            if (hasRow)
              Positioned(
                left: request.isIncoming ? 10 : null,
                right: request.isIncoming ? null : 10,
                top: _top,
                child: ViewOnceRow(
                  once: once.once,
                  itemId: request.entry.item.id,
                  child: KeyedSubtree(
                    key: _row,
                    child: request.isRound
                        ? const SizedBox.square(
                            dimension: 200,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF7799BB),
                              ),
                            ),
                          )
                        : KeyedSubtree(
                            key: bubble,
                            child: _bubble(_policy, palette),
                          ),
                  ),
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                height: 50,
                child: EditableText(
                  controller: TextEditingController(),
                  focusNode: field,
                  style: const TextStyle(fontSize: 16),
                  cursorColor: palette.accent,
                  backgroundCursorColor: palette.accent,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _bubble(MessageMediaPolicy policy, ChromePalette palette) => Builder(
    builder: (context) => DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: MessageMediaView(
          layout: policy.layout(
            MediaLayoutInput(
              text: MediaLayoutText.of(context),
              items: [request.entry.item],
              availableWidth: 240,
              listHeight: 600,
              isOutgoing: !request.isIncoming,
            ),
          ),
          items: [request.entry.item],
          policy: policy,
          isOutgoing: !request.isIncoming,
          contentOpened: false,
        ),
      ),
    ),
  );

  /// Taps the message in the chat; completes at once.
  Future<void> open({Duration settle = const Duration(seconds: 1)}) async {
    unawaited(openSurface());
    await tester.pump();
    await tester.pump();
    if (settle > Duration.zero) await run(settle);
  }

  Future<void> openSurface() => ViewOnceSurface.open(
    navigator.currentState!.overlay!.context,
    once: once.once,
    request: request,
    style: style,
    slots: slots,
    onRefused: refused.add,
    anchor: () => ViewOnceAnchor.between(
      _row.currentContext?.findRenderObject(),
      _chat.currentContext?.findRenderObject(),
    ),
    message: (context, surface) => KeyedSubtree(
      key: messageOnSurface,
      child: request.isRound
          ? const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF99BBDD), Color(0xFF446688)],
                ),
              ),
            )
          : _bubble(
              ViewOnceMedia.over(_policy, surface.style),
              ChromeThemeScope.paletteOf(context),
            ),
    ),
  );

  /// Lets [time] pass, a frame each sixtieth of a second.
  Future<void> run(Duration time) async {
    const step = Duration(microseconds: 16667);
    for (var left = time; left > Duration.zero; left -= step) {
      await tester.pump(step);
    }
  }

  Finder get message => find.byKey(messageOnSurface, skipOffstage: false);
  Rect get messageRect => tester.getRect(message);
  Rect get rowRect => tester.getRect(find.byKey(_row));

  /// Whether the row is painted.
  bool get showsRow => !tester
      .widget<IgnorePointer>(
        find
            .descendant(
              of: find.byType(ViewOnceRow),
              matching: find.byType(IgnorePointer),
            )
            .first,
      )
      .ignoring;
}

/// Something behind the message for the blur to show.
final class _Lines extends CustomPainter {
  const _Lines(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 20.0; y < size.height; y += 90) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          y % 180 < 90 ? 10 : 120,
          y,
          size.width - (y % 180 < 90 ? 110 : 10),
          y + 60,
          const Radius.circular(14),
        ),
        Paint()..color = color.withValues(alpha: y % 180 < 90 ? 0.25 : 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(_Lines oldDelegate) => oldDelegate.color != color;
}
