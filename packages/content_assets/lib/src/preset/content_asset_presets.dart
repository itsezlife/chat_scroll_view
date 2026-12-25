import 'dart:math' as math;
import 'dart:ui';

import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart';

/// The presets of the surfaces that show content in a chat: a panel cell, a
/// glyph or a custom emoji set in message text, an emoji-only message, the
/// single-emoji sticker and a round video message.
///
/// They build on the core's `AssetPresets.square` and `AssetPresets.media`,
/// which stay in `mpx_core`; these name the chat's own surfaces and their
/// rules.
///
/// ## Raster previews
///
/// Content that loads shows a stand-in first. A raster preview is one of
/// them: a picture of a few dozen pixels, blurred, that the descriptor
/// carries or the pipeline derived from the content once it was drawn
/// (`AssetProfile.rasterPreview`). Whether a surface shows it is the
/// surface's choice, by what it shows:
///
/// | Surface | Raster preview |
/// | --- | --- |
/// | A sticker, mask or custom emoji: a panel cell ([keyboardCell]), set in text ([inlineMessage], [inlineFontSize]), an emoji-only message ([emojiOnly]), the single-emoji sticker ([emojiSticker]) | no: it rises over its outline or nothing, with a short fade |
/// | A GIF in a panel cell ([panelRasterPreviews]) | yes: the blurred still under the clip until it plays |
/// | A picture or video of a media message ([messagePicture]), a round video ([roundVideo]) | yes |
///
/// A sticker is drawn over a transparent ground, so a blurred square under it
/// reads as a smear and shows through its transparent parts until it is
/// opaque. Each preset takes `rasterPreview` for a host that wants the other
/// choice.
abstract final class ContentAssetPresets {
  /// A cell of a content grid or strip: a square of [extent] logical pixels,
  /// decoded at [devicePixelRatio] as [decodeMode] and filled as [fit].
  ///
  /// Plays and loops while visible unless [animate] is false (a grid that
  /// should show stills). One that does not [loop] plays the pass under way
  /// to its end and rests on the first frame: a cell's picture taken over by
  /// a surface where it comes to rest.
  ///
  /// A playing cell of at most [smallCellExtent] logical pixels is small: it
  /// plays at half rate (`AssetProfile.halfFrameRate`) and decodes at most
  /// [smallCellPixels] on a side, however dense the screen. This is the
  /// rule for a sticker drawn at up to 90 dp (rendered at
  /// 160 px at most, every second frame): a grid of small playing cells is
  /// what a content panel shows most of, and at full rate and size it costs
  /// a render and a post per cell every frame. A still cell keeps its full
  /// pixels: it is drawn once.
  ///
  /// Shows no raster preview unless [rasterPreview]: a cell shows a sticker
  /// or a custom emoji unless it shows a GIF ([panelRasterPreviews]).
  static AssetPreset keyboardCell({
    required double extent,
    required double devicePixelRatio,
    bool animate = true,
    bool loop = true,
    AssetDecodeMode decodeMode = AssetDecodeMode.original,
    AssetFit fit = AssetFit.contain,
    bool rasterPreview = false,
  }) {
    final small = animate && extent <= smallCellExtent;
    final full = AssetSpec.atDensity(
      logicalWidth: extent,
      logicalHeight: extent,
      devicePixelRatio: devicePixelRatio,
      decodeMode: decodeMode,
    );
    final pixels = small
        ? math.min(full.pixelWidth, smallCellPixels)
        : full.pixelWidth;
    return AssetPreset(
      size: Size.square(extent),
      spec: AssetSpec(
        pixelWidth: pixels,
        pixelHeight: pixels,
        decodeMode: decodeMode,
      ),
      profile: AssetProfile(
        animate: animate,
        loop: loop,
        fit: fit,
        halfFrameRate: small,
        rasterPreview: rasterPreview,
      ),
    );
  }

  /// The kinds of content whose raster preview a panel cell shows: a GIF,
  /// whose blurred still stands under the clip until it plays. A sticker or
  /// a custom emoji shows none (see "Raster previews" above).
  static const Set<SemanticKind> panelRasterPreviews = {SemanticKind.gif};

  /// The largest extent, in logical pixels, of a [keyboardCell] that plays
  /// as a small one.
  static const double smallCellExtent = 90;

  /// The most pixels on a side a small playing [keyboardCell] decodes at.
  static const int smallCellPixels = 160;

  /// Content set inline in text whose line is [ascent] + [descent] tall: a
  /// square of 1.2 times that, rounded to whole device pixels at
  /// [devicePixelRatio].
  ///
  /// This is the rule for inline custom emoji: the box
  /// follows the font's vertical metrics, not its em, because an emoji is
  /// wider than the em of the font it sits in. Every embed of a paragraph
  /// takes the same metrics, so they share one spec and one cache entry per
  /// key. [ascent] and [descent] are positive logical pixels, as
  /// `InlineEmbedMetrics` carries them.
  ///
  /// The pixel size is rounded, not rounded up like `AssetSpec.atDensity`,
  /// and the logical [AssetPreset.size] is that pixel count over the density,
  /// so the decode is exactly the box the body reserves.
  ///
  /// Plays and loops while visible unless [animate] is false. Pass
  /// [AssetDecodeMode.template] for content the surrounding text colour
  /// tints. Shows no raster preview unless [rasterPreview].
  static AssetPreset inlineMessage({
    required double ascent,
    required double descent,
    required double devicePixelRatio,
    AssetDecodeMode decodeMode = AssetDecodeMode.original,
    bool animate = true,
    bool rasterPreview = false,
  }) {
    assert(
      ascent > 0 && descent > 0 && devicePixelRatio > 0,
      'An inline preset needs positive metrics and density.',
    );
    final pixels = math.max(
      1,
      (_inlineExtentPerLine * (ascent + descent) * devicePixelRatio).round(),
    );
    return AssetPreset(
      size: Size.square(pixels / devicePixelRatio),
      spec: AssetSpec(
        pixelWidth: pixels,
        pixelHeight: pixels,
        decodeMode: decodeMode,
      ),
      profile: AssetProfile(animate: animate, rasterPreview: rasterPreview),
    );
  }

  /// Content set in text that has no font metrics to ask: a square of 1.2
  /// times [fontSize], decoded at [devicePixelRatio].
  ///
  /// For a surface that knows only the font size of its text. A body that
  /// lays text out has the ascent and descent and uses [inlineMessage]
  /// instead, which is this preset's rule. Plays and loops while
  /// visible unless [animate] is false. Shows no raster preview unless
  /// [rasterPreview].
  static AssetPreset inlineFontSize({
    required double fontSize,
    required double devicePixelRatio,
    AssetDecodeMode decodeMode = AssetDecodeMode.original,
    bool animate = true,
    bool rasterPreview = false,
  }) => AssetPresets.square(
    extent: fontSize * _inlineExtentPerLine,
    devicePixelRatio: devicePixelRatio,
    decodeMode: decodeMode,
    profile: AssetProfile(animate: animate, rasterPreview: rasterPreview),
  );

  /// One item of an emoji-only message laid out as text, at the font size
  /// [step] its count gives: a square of [step] plus [emojiOnlyBoxPadding],
  /// decoded at [devicePixelRatio].
  ///
  /// A step is a font size in logical pixels, so this package does not know
  /// the viewport's table of steps. Each step is its own size and so its own
  /// cache entry; the same step at the same density is one. Custom emoji
  /// animate and loop; pass [animate] false for an item that is a still.
  /// Shows no raster preview unless [rasterPreview].
  static AssetPreset emojiOnly({
    required double step,
    required double devicePixelRatio,
    bool animate = true,
    bool rasterPreview = false,
  }) => AssetPresets.square(
    extent: step + emojiOnlyBoxPadding,
    devicePixelRatio: devicePixelRatio,
    profile: AssetProfile(animate: animate, rasterPreview: rasterPreview),
  );

  /// The single-emoji sticker: a square of [extent] logical pixels, decoded
  /// at that size at [devicePixelRatio].
  ///
  /// It plays once and does not loop, then rests on [restFrame] (the first
  /// frame by default) until the host replays it
  /// (`AssetBinding.replay`). [autoplay] says whether it starts when it
  /// attaches; the host decides it (a memory of what already played, per
  /// chat), never the cache. With [autoplay] false the sticker holds its
  /// first frame until the host replays it. Shows no raster preview unless
  /// [rasterPreview].
  static AssetPreset emojiSticker({
    required double extent,
    required double devicePixelRatio,
    bool autoplay = true,
    AssetRestFrame restFrame = AssetRestFrame.first,
    bool rasterPreview = false,
  }) => AssetPresets.square(
    extent: extent,
    devicePixelRatio: devicePixelRatio,
    profile: AssetProfile(
      animate: autoplay,
      loop: false,
      restFrame: restFrame,
      rasterPreview: rasterPreview,
    ),
  );

  /// A round video message: a circle of [diameter] logical pixels, decoded
  /// at that size at [devicePixelRatio], filled (the clip's centre is kept),
  /// playing and looping silently while visible unless [autoplay] is false.
  ///
  /// Round (`AssetPreset.isRound`): its stand-ins are drawn enlarged in the
  /// circle and its status control takes the round size of the platform's
  /// style. A surface passes the bubble's colour as the view's underlay, so
  /// the circle is filled until the clip has faded in.
  static AssetPreset roundVideo({
    required double diameter,
    required double devicePixelRatio,
    bool autoplay = true,
  }) => AssetPresets.round(
    diameter: diameter,
    devicePixelRatio: devicePixelRatio,
    profile: AssetProfile(animate: autoplay, fit: AssetFit.cover),
  );

  /// A picture of a media message: a cell of [size] logical pixels showing a
  /// picture of [pictureSize], drawn as [fit], decoded at [devicePixelRatio]
  /// only as large as the cell draws it (`AssetPresets.picture`), and at
  /// most [maxPixelExtent] on its longer side.
  ///
  /// A still unless [animate]. A chat scrolls past hundreds of these, and
  /// every one kept for the scroll back costs its decode: a 1280 px photo is
  /// about 5 MiB decoded whole and 0.75 MiB in a four-photo album's tile, so
  /// a budget keeps six times as many tiles at the cell's size.
  static AssetPreset messagePicture({
    required Size size,
    required double devicePixelRatio,
    Size? pictureSize,
    AssetFit fit = AssetFit.cover,
    bool animate = false,
    int maxPixelExtent = messagePictureMaxExtent,
  }) => AssetPresets.picture(
    size: size,
    pictureSize: pictureSize,
    devicePixelRatio: devicePixelRatio,
    profile: AssetProfile(animate: animate, fit: fit),
    maxPixelExtent: maxPixelExtent,
  );

  /// The longest side, in pixels, a [messagePicture] decodes at, whatever
  /// its cell: the size a chat's server keeps a photo at.
  static const int messagePictureMaxExtent = 1280;

  /// The cache budgets of a chat on a device that grants an app
  /// [appMemoryBytes] (`DeviceMemory.appBytes` in `mpx`): [chatStillScale]
  /// and [chatAnimatedScale] of it, the floors when the device is short of
  /// memory ([lowMemory]), and [unreadChatBudgets] where the device tells
  /// nothing (null: the web, a platform without the native side).
  ///
  /// This is the reference's rule, a share of the memory class with a floor
  /// and a ceiling, at shares for a cache that, unlike the reference's,
  /// counts only the pictures nobody shows: a quarter of a 256 MiB class
  /// keeps 64 MiB of stills, about 20 photo messages or 80 album tiles
  /// decoded at their cell's size beyond the ones on screen.
  static AssetCacheBudgets chatBudgets({
    required int? appMemoryBytes,
    bool lowMemory = false,
  }) => AssetCacheBudgets.scaled(
    memoryBytes: appMemoryBytes,
    still: chatStillScale,
    animated: chatAnimatedScale,
    lowMemory: lowMemory,
    fallback: unreadChatBudgets,
  );

  /// The still tier of [chatBudgets]: a quarter of the app's memory, 24 MiB
  /// (the core's default) to 128 MiB.
  static const AssetBudgetScale chatStillScale = AssetBudgetScale(
    fraction: 1 / 4,
    floorBytes: 24 * _mebibyte,
    ceilingBytes: 128 * _mebibyte,
  );

  /// The animated tier of [chatBudgets]: an eighth of the app's memory,
  /// 32 MiB (the core's default) to 64 MiB. Animations decode at one size
  /// whatever their cell (`AssetPresets.animation`), so their entries do not
  /// shrink with the cell and their tier grows less.
  static const AssetBudgetScale chatAnimatedScale = AssetBudgetScale(
    fraction: 1 / 8,
    floorBytes: 32 * _mebibyte,
    ceilingBytes: 64 * _mebibyte,
  );

  /// The budgets of [chatBudgets] where the device tells nothing: 48 MiB of
  /// stills and 32 MiB of animations, the figures of a 192 MiB class.
  static const AssetCacheBudgets unreadChatBudgets = AssetCacheBudgets(
    stillBytes: 48 * _mebibyte,
    animatedBytes: 32 * _mebibyte,
  );

  static const int _mebibyte = 1024 * 1024;

  /// Logical pixels an emoji-only item's box adds to its font size (the box is
  /// the font size plus 4 dp).
  static const double emojiOnlyBoxPadding = 4;

  static const double _inlineExtentPerLine = 1.2;
}
