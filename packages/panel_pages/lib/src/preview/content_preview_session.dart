import 'dart:developer' show TimelineTask;
import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:panel_catalog/panel_catalog.dart' show PanelCatalogViewport;
import 'package:panel_pages/src/menu/catalog_menu_icons.dart';
import 'package:panel_pages/src/policy/catalog_page_policy.dart';
import 'package:panel_pages/src/preview/content_preview_item.dart';
import 'package:panel_pages/src/preview/content_preview_layout.dart';
import 'package:panel_pages/src/preview/content_preview_menu.dart';
import 'package:panel_pages/src/preview/content_preview_op.dart';
import 'package:panel_pages/src/preview/preview_trace.dart';
import 'package:panel_pages/src/theme/chrome_catalog_theme.dart';
import 'package:panel_shell/panel_shell.dart';

/// The host's handle on the content previews of its panel and its sheets:
/// the content library they read their menus from, and the one preview that
/// is up, which a back press closes ([dismiss]).
///
/// A preview stands over the whole window in an overlay, outside any route,
/// so the system back reaches whatever the host routes it to (its panel's
/// back handling) and not the preview. The host asks [dismiss] first and
/// stops there when it answers true: the preview, menu and all, closes on
/// back.
///
/// It is a [PeekController]: [blursBackground] is the one setting every
/// peek reads. Created and disposed by the host, after the pages and sheets
/// that use it.
final class ContentPreviewController extends PeekController {
  /// A controller whose previews read [library] (null: no item that depends
  /// on the library is offered).
  ContentPreviewController({this.library});

  /// The content library the previews' menus read: whether a sticker is a
  /// favourite, a GIF saved. Read only; every edit is asked of the host.
  final ContentLibrary? library;
}

/// A content preview: a sticker, GIF or custom emoji shown large over the
/// window while a finger holds its cell, with the menu of what can be done
/// with it.
///
/// It is one [CatalogLongPressSession] every surface opens the same way: the panel's
/// sticker grid (its favourites and recents too), its GIF page and its
/// custom emoji cells, and a pack sheet's grid. A unicode emoji is never
/// previewed.
///
/// It is the content site of the **peek** core: the gesture is
/// [PeekPolicy.sticker], [PeekPolicy.gif] or [PeekPolicy.contentPointer]
/// played by a [PeekSession]; the sticker over its emoji line, the GIF's
/// arrow and the menu are its own frame.
///
/// ## Opening
///
/// The opener begins it when its cell has been held [touchHoldDelay] (a
/// finger) or [pointerHoldDelay] (a mouse: the drag time),
/// with the cell the press is on. It comes up over [showDuration], linearly,
/// growing from its centre as it fades in over a dim of the window
/// ([dimDark] or [dimLight] by the theme, at [dimAlpha] of its own alpha).
/// A finger feels it (a long-press vibration).
///
/// ## While the finger is down
///
/// - A sticker or custom emoji follows the finger: over another cell that
///   is previewed (`itemAt`), it shows that one instead, with a light tick
///   (a selection click), and a menu that was up goes.
/// - A GIF does not switch under a finger: moving up drags it up to
///   [gifSwipeLimit], with a rubber band, and at [gifSwipeMenu] its menu
///   opens; an arrow over it says so until then. Under a mouse a GIF
///   switches as a sticker does, and never opens a menu.
/// - The menu opens by itself after [stickerMenuDelay] (a sticker of a pack,
///   or a custom emoji) or [gifMenuDelay] (a GIF), when it has an item, with
///   the same haptic as the opening. A blur of the window fades in under it
///   (see [backdropDownscale]).
///
/// ## Ending
///
/// - Lifting before the menu is up closes the preview: nothing is sent (the
///   long press already kept the tap from the cell).
/// - Lifting after the menu is up keeps both; an item chosen asks the opener
///   (see [ContentPreviewActions]) and closes the preview, as does a press
///   anywhere else, or [close] (the host's back, through
///   [ContentPreviewController.dismiss]).
/// - A mouse gets a preview with no menu, and lifting closes
///   it. Its actions are the cell's context menu
///   ([ContentPreviewMenu.entriesOf]).
/// - [openMenu] opens the menu at once (after [instantMenuDelay]): a tap on a
///   cell of a sheet that shows the preview and its actions straight away.
///   It is felt once, as its menu comes up; the opening itself plays none.
///
/// ## Holds
///
/// The preview stands outside the panel's box: the opener's hold on the
/// panel's auto-hide is released by the session as it starts to close.
///
/// While it is open everything else [assets] draws holds its frame (the
/// panel, the chat, a sheet under it): the session takes a background hold
/// of the scope ([ContentAssetScope.holdBackground]) as it opens and gives it
/// back as it starts to close, and they go on from their frames. The clock
/// keeps running for the preview, which is drawn in the foreground
/// (`AssetProfile.foreground`): each item it shows plays its own pass from
/// the first frame, the first one and every one the finger slides to. Heavy
/// operations stop as the preview opens and start again as it closes, and
/// the preview's animation goes to frame 0 on each open.
final class ContentPreviewSession implements CatalogLongPressSession {
  ContentPreviewSession._({
    required this.assets,
    required this.actions,
    required this.library,
    required this.kind,
    required this.keyboardHeight,
    required PanelPageHold? hold,
  }) : _hold = hold,
       _background = assets.holdBackground();

  /// Opens a preview of [item] over the window of [context], drawn through
  /// [assets], whose menu offers what [actions] gives.
  ///
  /// - [library]: what the menu reads (favourite, saved); null offers none
  ///   of the items that depend on it.
  /// - [itemAt]: the previewed item under a global point, or null; how a
  ///   sticker or custom emoji follows the finger to another cell. A grid
  ///   over a `PanelCatalogViewport` answers with its controller's `leafAt`
  ///   and [ContentPreviewItem.ofLeaf]. Null: the preview stays on [item].
  /// - [kind]: the pointer that pressed; a mouse gets no menu.
  /// - [openMenu]: the menu comes up at once, whatever [kind].
  /// - [hold]: the opener's hold on the panel's auto-hide, released as the
  ///   preview starts to close.
  /// - [controller]: the host's handle, which closes the preview on back.
  /// - [keyboardHeight]: the height assumed for a keyboard,
  ///   which the preview stays above where the window is tall enough.
  ///
  /// Places the preview in the nearest root `Overlay` and re-provides the
  /// chrome theme, strings, motion and direction of [context].
  static ContentPreviewSession show({
    required BuildContext context,
    required ContentPreviewItem item,
    required ContentAssetScope assets,
    required ContentPreviewActions actions,
    ContentLibrary? library,
    ContentPreviewItem? Function(Offset globalPosition)? itemAt,
    PointerDeviceKind kind = PointerDeviceKind.touch,
    bool openMenu = false,
    PanelPageHold? hold,
    ContentPreviewController? controller,
    double keyboardHeight = ContentPreviewLayout.defaultKeyboardHeight,
  }) {
    // The menu comes up after a hold: its icons are decoded by then.
    CatalogMenuIcons.warm();
    final mouse = kind == PointerDeviceKind.mouse;
    final session = ContentPreviewSession._(
      assets: assets,
      actions: actions,
      library: library,
      kind: kind,
      keyboardHeight: keyboardHeight,
      hold: hold,
    );
    // The scrim takes its still as the peek opens, between frames, before
    // the preview paints, and long before the menu: the window it shows is
    // held from here on. A mouse gets no menu, and so no still.
    final preset = _scrimPreset(pointer: mouse, still: !mouse || openMenu);
    final report = _ScrimReport(preset);
    PreviewTrace.begin(PreviewTrace.scrimCapture);
    final peek = PeekSession.show<ContentPreviewItem>(
      context,
      source: item,
      policy: switch (item.kind) {
        _ when mouse => PeekPolicy.contentPointer,
        ContentPreviewKind.gif => PeekPolicy.gif,
        ContentPreviewKind.sticker => PeekPolicy.sticker,
        ContentPreviewKind.customEmoji => PeekPolicy.customEmoji,
      },
      frame: _ContentPreviewFrame(session),
      sourceAt: itemAt,
      controller: controller,
      scrim: preset,
      stillWithMenu: true,
      withMenu: openMenu,
      menuDelayOf: mouse ? (_) => null : _menuDelayOf,
      onClosing: session._release,
      onScrimPhase: report.call,
    );
    PreviewTrace.end(PreviewTrace.scrimCapture);
    // A content policy replaces a peek that is up, so the controller never
    // refuses one.
    session._peek =
        peek ??
        (throw StateError('A content preview replaces the one that is up.'));
    return session;
  }

  // A sticker opens its menu by itself only when it has a pack; a custom
  // emoji always.
  static Duration? _menuDelayOf(ContentPreviewItem item) => switch (item.kind) {
    ContentPreviewKind.gif => gifMenuDelay,
    ContentPreviewKind.customEmoji => stickerMenuDelay,
    ContentPreviewKind.sticker when item.pack != null => stickerMenuDelay,
    ContentPreviewKind.sticker => null,
  };

  /// How long a finger holds a cell before the preview opens: 200 ms.
  static const Duration touchHoldDelay = PeekTiming.contentHold;

  /// How long a mouse button holds a cell before the preview opens.
  static const Duration pointerHoldDelay = PeekTiming.contentPointerHold;

  /// How long the preview takes to come up or go: 120 ms
  /// ([PeekMotion.content]).
  static const Duration showDuration = Duration(milliseconds: 120);

  /// How long a preview a mouse opened takes to fade in or out, at its full
  /// size: 150.
  /// ([PeekMotion.contentPointer]).
  static const Duration pointerShowDuration = Duration(milliseconds: 150);

  /// When the menu of a sticker or custom emoji opens on its own:
  /// 1300 ms after the preview.
  static const Duration stickerMenuDelay = PeekTiming.stickerMenu;

  /// When a GIF's menu opens on its own: 2000 ms after the preview.
  static const Duration gifMenuDelay = PeekTiming.gifMenu;

  /// When the menu of a preview opened by a tap comes up: one frame.
  static const Duration instantMenuDelay = PeekTiming.instantMenu;

  /// How far up a GIF can be dragged: 60.
  static const double gifSwipeLimit = 60;

  /// How far up a GIF is dragged when its menu opens: 55.
  static const double gifSwipeMenu = 55;

  /// How long a dragged GIF takes to settle back once its menu is up:
  /// 350 ms ([PeekMotion.pullSettle]).
  static const Duration gifSwipeSettle = Duration(milliseconds: 350);

  /// The curve of that settling: the cubic (0.25, 0.1, 0.25, 1).
  static const Curve gifSwipeSettleCurve = Curves.ease;

  /// The rubber band's factor: 200.
  static const double gifSwipeFactor = 200;

  /// The dim over a dark theme: `0x71000000`.
  static const Color dimDark = Color(0x71000000);

  /// The dim over a light theme: `0x64E6E6E6`.
  static const Color dimLight = Color(0x64E6E6E6);

  /// The alpha the dim is drawn at, of 255, when the preview is up,
  /// scaled by the show's progress and multiplied into the colour's own
  /// alpha.
  static const int dimAlpha = 180;

  /// The blur under the menu is a still of the window captured at 1/15 of
  /// its device pixels as the preview opens, stack-blurred on the CPU
  /// ([backdropBlurRadius]) and toned ([backdropToneDark] or
  /// [backdropToneLight]) soon after, then drawn stretched under the dim.
  /// Only its opacity animates, over [showDuration], as the menu comes and
  /// goes. The menu never waits for it: until the still is made, the menu is
  /// over the dim alone.
  ///
  /// These values, with the dim's and the fades', are those of
  /// [ChromeScrimPreset.contentPreview], the scrim the preview is drawn
  /// over.
  static const double backdropDownscale = 15;

  /// The stack blur's radius, in the captured pixels: 15.
  static const int backdropBlurRadius = 15;

  /// The still's tone over a dark theme: saturation up 0.04, brightness
  /// down 0.04.
  static const ({double saturation, double brightness}) backdropToneDark = (
    saturation: 0.04,
    brightness: -0.04,
  );

  /// The still's tone over a light theme: saturation up 0.25, brightness
  /// down 0.07.
  static const ({double saturation, double brightness}) backdropToneLight = (
    saturation: 0.25,
    brightness: -0.07,
  );

  // The content preview's scrim: a mouse's dim fades over the mouse's show,
  // its still (when there is one) over the touch's 120 ms all the same.
  // With no still wanted the preset is a dim alone, so nothing is captured.
  static ChromeScrimPreset _scrimPreset({
    required bool pointer,
    required bool still,
  }) {
    var preset = ChromeScrimPreset.contentPreview;
    if (pointer) {
      preset = preset.copyWith(
        dimFade: ScrimMotion.contentPreviewPointer,
        stillFade: ScrimMotion.contentPreview,
      );
    }
    if (still) return preset;
    return ChromeScrimPreset(
      name: preset.name,
      dimDark: preset.dimDark,
      dimLight: preset.dimLight,
      dimOpacity: preset.dimOpacity,
      dimFade: preset.dimFade,
      stillFade: preset.stillFade,
      closeOn: preset.closeOn,
      closesOnEscape: preset.closesOnEscape,
      closesOnBack: preset.closesOnBack,
    );
  }

  /// The draws the content is resized from: the cache's.
  final ContentAssetScope assets;

  /// What the menu offers.
  final ContentPreviewActions actions;

  /// What the menu reads.
  final ContentLibrary? library;

  /// The pointer that opened the preview.
  final PointerDeviceKind kind;

  /// The height a keyboard is taken to have.
  final double keyboardHeight;

  final PanelPageHold? _hold;
  final AssetBackgroundHold _background;
  late final PeekSession<ContentPreviewItem> _peek;
  // The menu's items from the moment it comes up, until a slide clears it.
  List<ContentPreviewAction>? _$menu;
  ContentPreviewItem? _$menuOf;

  /// What the preview shows now.
  ContentPreviewItem get item => _peek.source.value;

  /// What the preview shows, told as it follows the finger to another cell.
  ValueListenable<ContentPreviewItem> get shown => _peek.source;

  /// Whether the grid under the preview draws the cell of [kind] it shows
  /// smaller while it is open: a sticker's. A custom emoji's and a GIF's
  /// cells keep their size.
  static bool shrinksCellOf(ContentPreviewKind kind) =>
      kind == ContentPreviewKind.sticker;

  /// The items of the menu while it is up, or null.
  List<ContentPreviewAction>? get menu => _menuOf(_peek.phase.value);

  @override
  ValueListenable<bool> get isOpen => _peek.isOpen;

  // --- The gesture ----------------------------------------------------------

  @override
  void update(LongPressMoveUpdateDetails details) =>
      _peek.update(details.globalPosition);

  @override
  void end(LongPressEndDetails details) => _peek.end();

  @override
  void cancel() => _peek.cancel();

  /// Closes the preview, menu and all, over [showDuration].
  void close() => _peek.close();

  // --- The menu -------------------------------------------------------------

  // The items are read once, as the menu comes up for the item shown, and
  // kept while it stays (through the close too).
  List<ContentPreviewAction>? _menuOf(PeekPhase phase) {
    final shown = item;
    final up = switch (phase) {
      PeekPhase$Closing() => _$menu != null,
      _ => phase.menuShown,
    };
    if (!up) {
      _$menu = null;
      return null;
    }
    if (_$menu == null || _$menuOf != shown) {
      _$menu = ContentPreviewMenu.of(shown, actions, library: library);
      _$menuOf = shown;
    }
    return _$menu;
  }

  bool _hasMenu(ContentPreviewItem item) =>
      ContentPreviewMenu.of(item, actions, library: library).isNotEmpty;

  void _choose(PeekView<ContentPreviewItem> view, ContentPreviewAction action) {
    final chosen = item;
    view.choose(() => ContentPreviewMenu.perform(action, chosen, actions));
  }

  // As the preview starts to close, or is taken away.
  void _release() {
    _hold?.release();
    _background.release();
  }
}

/// The content preview's look over the peek: the item at the content
/// layout's square, its emoji line, a GIF's arrow, and the menu under it.
final class _ContentPreviewFrame extends PeekFrame<ContentPreviewItem> {
  _ContentPreviewFrame(this.session);

  final ContentPreviewSession session;

  bool get _pointer => session.kind == PointerDeviceKind.mouse;

  @override
  PeekMotion get motion =>
      _pointer ? PeekMotion.contentPointer : PeekMotion.content;

  @override
  bool hasMenu(ContentPreviewItem source) => session._hasMenu(source);

  @override
  bool get menuOutlastsClose => true;

  @override
  Widget build(BuildContext context, PeekView<ContentPreviewItem> view) {
    final palette = ChromeThemeScope.paletteOf(context);
    final media = MediaQuery.maybeOf(context);
    final pointer = _pointer;
    return LayoutBuilder(
      builder: (context, constraints) {
        final item = view.source;
        final emoji = item.emoji;
        final layout = ContentPreviewLayout(
          window: constraints.biggest,
          padding: media?.viewPadding ?? EdgeInsets.zero,
          kind: item.kind,
          contentSize: item.size,
          emoji: emoji != null,
          swipe: view.offset,
          keyboardHeight: session.keyboardHeight,
          pointer: pointer,
        );
        final shown = view.progress;
        final menu = view.menuShown ? session._menuOf(view.phase) : null;
        final pull = view.pull;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fromRect(
              rect: layout.content,
              child: Transform.scale(
                scale: pointer ? 1 : shown,
                child: Opacity(
                  opacity: shown,
                  // Attached once it is painted: a playing view measures
                  // where it shows when it attaches and when it moves, and
                  // one attached under a transparent fade would wait for the
                  // next sweep to play.
                  child: shown > 0
                      ? _PreviewContent(
                          item: item,
                          // Not the box's own size, which drifts as a drag
                          // moves it: a new size attaches the content again,
                          // and a foreground attach plays from frame 0.
                          size: layout.extent,
                          assets: session.assets,
                        )
                      : const SizedBox.expand(),
                ),
              ),
            ),
            if (emoji != null)
              Positioned.fromRect(
                rect: layout.emoji,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: shown,
                    child: Text(
                      emoji,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: ContentPreviewLayout.emojiFontSize,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              ),
            if (item.kind == ContentPreviewKind.gif && menu == null && !pointer)
              Positioned(
                left: layout.square.center.dx - _SwipeArrow.width / 2,
                top:
                    layout.square.top -
                    (17 + 6 * pull / 60) -
                    _SwipeArrow.height,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: shown * (1 + pull / 60).clamp(0.0, 1.0),
                    child: _SwipeArrow(color: palette.onSurface),
                  ),
                ),
              ),
            if (menu != null)
              CustomSingleChildLayout(
                delegate: _MenuPlacement(
                  top: layout.menuTop,
                  bottom: media?.viewPadding.bottom ?? 0,
                ),
                // Hangs below the preview: unfolds from its top edge.
                child: ChromeAppear(
                  visible: !view.closing,
                  onHidden: view.menuHidden,
                  origin: Alignment.topCenter,
                  rows: menu.length,
                  borderRadius: BorderRadius.circular(_PreviewMenu.radius),
                  revealColor: palette.surfaceRaised,
                  shadows: _PreviewMenu.shadowsOf(palette),
                  child: _PreviewMenu(
                    item: item,
                    actions: menu,
                    onChoose: (action) => session._choose(view, action),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Centres the menu across the window with its top at [top], or higher
/// when it would pass the window's [bottom] padding: the popup window the
/// is kept on screen by the system.
final class _MenuPlacement extends SingleChildLayoutDelegate {
  const _MenuPlacement({required this.top, required this.bottom});

  final double top;
  final double bottom;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    (size.width - childSize.width) / 2,
    math.max(0, math.min(top, size.height - bottom - childSize.height)),
  );

  @override
  bool shouldRelayout(_MenuPlacement oldDelegate) =>
      oldDelegate.top != top || oldDelegate.bottom != bottom;
}

class _PreviewContent extends StatelessWidget {
  const _PreviewContent({
    required this.item,
    required this.size,
    required this.assets,
  });

  final ContentPreviewItem item;
  final Size size;
  final ContentAssetScope assets;

  @override
  Widget build(BuildContext context) {
    final density = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final gif = item.kind == ContentPreviewKind.gif;
    return ContentAssetView(
      content: item.key,
      scope: assets,
      semanticLabel: item.spokenName,
      preset: AssetPreset(
        size: size,
        spec: AssetSpec.atDensity(
          logicalWidth: size.width,
          logicalHeight: size.height,
          devicePixelRatio: density,
        ),
        profile: AssetProfile(
          animate: true,
          cornerRadius: gif ? ContentPreviewLayout.gifRadius : 0,
          foreground: true,
          // A GIF stands on its blurred still until it plays; a sticker or
          // an emoji rises over nothing, never over a blurred square.
          rasterPreview: gif,
        ),
      ),
      downloadContext: PanelCatalogViewport.catalogDownloadContext,
    );
  }
}

/// The arrow over a GIF that says a drag up opens its menu: a chevron.
class _SwipeArrow extends StatelessWidget {
  const _SwipeArrow({required this.color});

  static const double width = 24;
  static const double height = 12;

  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(width, height),
    painter: _ChevronPainter(color),
  );
}

final class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(2, size.height - 2)
        ..lineTo(size.width / 2, 2)
        ..lineTo(size.width - 2, size.height - 2),
      pen,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) => oldDelegate.color != color;
}

/// The menu card under the preview: a stack of items, each led by its icon.
class _PreviewMenu extends StatelessWidget {
  const _PreviewMenu({
    required this.item,
    required this.actions,
    required this.onChoose,
  });

  /// An item is 48 tall.
  static const double itemExtent = 48;

  /// The popup's corner radius: 12.
  static const double radius = 12;

  /// The popup's padding: 8.
  static const double padding = 8;

  /// An item's inset, 18 each side, and its text size, 16 at the regular
  /// weight.
  static const double itemInset = 18;
  static const double fontSize = 16;

  /// From the icon's start to the text's: the text is padded 43 at the start
  /// when the item has an icon, whatever the icon's own size
  /// (`CatalogMenuIcons.sizeOf`).
  static const double labelInset = 43;

  /// The narrowest the card is. Not traced.
  static const double minWidth = 200;

  /// The card's shadows in [palette], drawn by the appear motion under it.
  static List<BoxShadow> shadowsOf(ChromePalette palette) => [
    BoxShadow(
      color: palette.shadow.withValues(alpha: 0.28),
      blurRadius: 12,
      offset: const Offset(0, 3),
    ),
  ];

  final ContentPreviewItem item;
  final List<ContentPreviewAction> actions;
  final ValueChanged<ContentPreviewAction> onChoose;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final strings = ChromeStringsScope.panelOf(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: CatalogMenuIconScope(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surfaceRaised,
            borderRadius: BorderRadius.circular(radius),
          ),
          // The rows' press feedback stays inside the corners.
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: minWidth),
              child: IntrinsicWidth(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: padding),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final action in actions)
                        _PreviewMenuItem(
                          label: ContentPreviewMenu.labelOf(
                            action,
                            item,
                            strings,
                          ),
                          icon: action.icon,
                          attention: ContentPreviewMenu.isAttention(
                            action,
                            item,
                          ),
                          onTap: () => onChoose(action),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewMenuItem extends StatelessWidget {
  const _PreviewMenuItem({
    required this.label,
    required this.icon,
    required this.attention,
    required this.onTap,
  });

  final String label;
  final ChromeIconId icon;

  // Text and icon in the attention colour; otherwise the text and the icon
  // take the default item colours.
  final bool attention;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: ChromeInk(
        color: ChromeCatalogTheme.pressInkOf(palette),
        onTap: onTap,
        child: Container(
          height: _PreviewMenu.itemExtent,
          padding: const EdgeInsets.symmetric(
            horizontal: _PreviewMenu.itemInset,
          ),
          child: Row(
            children: [
              SizedBox(
                width: _PreviewMenu.labelInset,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ChromeIcon(
                    icon,
                    size: CatalogMenuIcons.sizeOf(icon),
                    color: attention ? palette.destructive : palette.iconIdle,
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: ChromeTypography.of(context).copyWith(
                    fontSize: _PreviewMenu.fontSize,
                    color: attention ? palette.destructive : palette.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One preview's scrim phases as its overlay events, with no id (a preview
/// knows no chat), and the span of its still on the timeline.
///
/// The scrim reports and never logs. The level and the fields are the
/// phase's own; only the op names are the preview's.
final class _ScrimReport {
  _ScrimReport(this.preset);

  static const _owner = 'contentPreview';

  final ChromeScrimPreset preset;
  TimelineTask? _still;

  void call(ChromeScrimPhase phase) {
    switch (phase) {
      case ChromeScrimPhase$Captured():
        _still = PreviewTrace.start(PreviewTrace.scrimStill);
      case ChromeScrimPhase$StillReady(glassSource: false) ||
          ChromeScrimPhase$CaptureFailed(glassSource: false) ||
          ChromeScrimPhase$Disposed():
        PreviewTrace.finish(_still);
        _still = null;
      case _:
        break;
    }
    final (error, stackTrace) = switch (phase) {
      ChromeScrimPhase$CaptureFailed(:final error, :final stackTrace) => (
        error,
        stackTrace,
      ),
      _ => (null, null),
    };
    ChatDiagnostics.current.emit(
      switch (phase.level) {
        ChromeScrimPhaseLevel.trace => ChatEventLevel.trace,
        ChromeScrimPhaseLevel.debug => ChatEventLevel.debug,
        ChromeScrimPhaseLevel.error => ChatEventLevel.error,
      },
      ChatEventCategory.overlay,
      ContentPreviewOp.ofScrim(phase),
      fields: () => {'owner': _owner, 'preset': preset.name, ...phase.fields},
      error: error,
      stackTrace: stackTrace,
    );
  }
}
