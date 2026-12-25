import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeAlert, ChromeInk, ChromeInkKind, MediaStrings;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart'
    show MediaDimensions, TypefaceKey, VideoOutput;
import 'package:mpx_editor/mpx_editor.dart';

/// The media editor in the app's words: its own look, with every label in
/// the language of the app, and the app's press feedback.
abstract final class AppEditorSkin {
  /// The editor's skin on the platform of [context].
  static EditorSkin of(BuildContext context) =>
      EditorSkin(lookFor(EditPolicyScope.environmentOf(context), context.l10n));

  /// The preset of [environment] with the words of [l10n].
  static EditorLook lookFor(
    EditEnvironment environment,
    AppLocalizations l10n,
  ) {
    final preset = EditorLook.forEnvironment(environment);
    return preset.copyWith(
      labels: _labels(l10n),
      colours: _colours(l10n),
      press: preset.press.copyWith(builder: () => _pressed),
      draw: preset.draw.copyWith(labels: _draw(l10n)),
    );
  }

  // Every button, menu and sheet of the editor presses as the chat's do.
  static Widget _pressed(BuildContext context, EditorPressFeedback press) {
    final kind = ChromeInkKind.forPlatform(defaultTargetPlatform);
    final ink = ChromeInk(
      kind: kind,
      onTap: press.onPressed,
      color: switch (kind) {
        ChromeInkKind.highlight => press.tokens.pressFill,
        ChromeInkKind.ripple || ChromeInkKind.pointer => press.splash,
      },
      hoverColor: press.tokens.hoverFill,
      circleRadius: press.radius,
      // A row's plate may be opaque: over its words it would hide them.
      behindChild: press.radius == null,
      borderRadius: BorderRadius.circular(press.corners),
      child: press.child,
    );
    return switch (press.onHeld) {
      final onHeld? => GestureDetector(onLongPress: onHeld, child: ink),
      null => ink,
    };
  }

  /// Asks before changes are dropped, in the app's own alert over the editor
  /// ([EditSlots.confirmDiscard]).
  static Future<bool> confirmDiscard(
    BuildContext context,
    EditDiscardReason reason,
  ) async =>
      await ChromeAlert.show(
        context,
        title: context.l10n.editorDiscardTitle,
        message: context.l10n.editorDiscardText,
        confirm: context.l10n.editorDiscard,
        cancel: context.l10n.editorCancel,
      ) ??
      false;

  /// What to say of content that moved in the editor and is not in the result
  /// as it was.
  static String motionLost(MotionLoss loss, AppLocalizations l10n) =>
      switch (loss) {
        MotionLoss.still => l10n.editorMotionStill,
        MotionLoss.order => l10n.editorMotionReordered,
      };

  static EditorLabels _labels(AppLocalizations l10n) => EditorLabels(
    done: l10n.editorDone,
    cancel: l10n.editorCancel,
    reset: l10n.editorReset,
    auto: l10n.editorAuto,
    undo: l10n.editorUndo,
    redo: l10n.editorRedo,
    discardTitle: l10n.editorDiscardTitle,
    discardText: l10n.editorDiscardText,
    discard: l10n.editorDiscard,
    notOpened: l10n.editorNotOpened,
    notEncodable: l10n.editorNotEncodable,
    notRestored: l10n.editorNotRestored,
    notFinished: l10n.editorNotFinished,
    videoTooLarge: l10n.editorVideoTooLarge,
    paintFull: l10n.editorPaintFull,
    photoQuality: l10n.editorPhotoQuality,
    photoHd: l10n.editorPhotoHd,
    photoSd: l10n.editorPhotoSd,
    frame: l10n.editorFrame,
    wheel: l10n.editorWheel,
    turn: l10n.editorTurn,
    mirror: l10n.editorMirror,
    ratios: l10n.editorRatios,
    ratioFree: l10n.editorRatioFree,
    ratioOriginal: l10n.editorRatioOriginal,
    ratioSquare: l10n.editorRatioSquare,
    corners: l10n.editorCorners,
    cornersHint: l10n.editorCornersHint,
    cornersLarge: l10n.editorCornersLarge,
    cornersMedium: l10n.editorCornersMedium,
    cornersSmall: l10n.editorCornersSmall,
    cornersNone: l10n.editorCornersNone,
    adjust: l10n.editorAdjust,
    tints: l10n.editorTints,
    blur: l10n.editorBlur,
    curves: l10n.editorCurves,
    skin: l10n.editorSkin,
    enhance: l10n.editorEnhance,
    exposure: l10n.editorExposure,
    contrast: l10n.editorContrast,
    saturation: l10n.editorSaturation,
    warmth: l10n.editorWarmth,
    fade: l10n.editorFade,
    highlights: l10n.editorHighlights,
    shadows: l10n.editorShadows,
    vignette: l10n.editorVignette,
    grain: l10n.editorGrain,
    sharpen: l10n.editorSharpen,
    brightness: l10n.editorBrightness,
    tintShadows: l10n.editorTintShadows,
    tintHighlights: l10n.editorTintHighlights,
    intensity: l10n.editorIntensity,
    none: l10n.editorNone,
    blurOff: l10n.editorBlurOff,
    blurRadial: l10n.editorBlurRadial,
    blurLinear: l10n.editorBlurLinear,
    curveAll: l10n.editorCurveAll,
    curveRed: l10n.editorCurveRed,
    curveGreen: l10n.editorCurveGreen,
    curveBlue: l10n.editorCurveBlue,
    brush: l10n.editorBrush,
    shapes: l10n.editorShapes,
    text: l10n.editorText,
    stickers: l10n.editorStickers,
    allColours: l10n.editorAllColours,
    trim: l10n.editorTrim,
    mute: l10n.editorMute,
    quality: l10n.editorQuality,
    cover: l10n.editorCover,
    muted: l10n.editorMuted,
    unmuted: l10n.editorUnmuted,
    qualityFixed: l10n.editorQualityFixed,
    qualityLow: l10n.editorQualityLow,
    qualityHigh: l10n.editorQualityHigh,
    play: l10n.editorPlay,
    pause: l10n.editorPause,
    qualityWhole: l10n.editorQualityWhole,
    setCover: l10n.editorSetCover,
    coverFromPhotos: l10n.editorCoverFromPhotos,
    trimStart: l10n.editorTrimStart,
    trimEnd: l10n.editorTrimEnd,
    position: l10n.editorPosition,
    describeVideo: (output) =>
        _videoLine(output, ChromeStringsL10n.of(l10n).media),
    cutout: l10n.editorCutout,
    cutoutHint: l10n.editorCutoutHint,
    undoCut: l10n.editorUndoCut,
    erase: l10n.editorErase,
    restore: l10n.editorRestore,
    outline: l10n.editorOutline,
    brushSize: l10n.editorBrushSize,
    notCutOut: l10n.editorNotCutOut,
    motionStill: l10n.editorMotionStill,
    motionReordered: l10n.editorMotionReordered,
  );

  // `1280x720, 0:08, ~2,3 МБ`: the lengths and sizes of the app's strings.
  static String _videoLine(VideoOutput output, MediaStrings media) {
    final MediaDimensions(:width, :height) = output.compression.size;
    return [
      '${width}x$height',
      media.duration(output.duration),
      if (output.estimatedBytes case final bytes?) '~${media.size(bytes)}',
    ].join(', ');
  }

  static ColorLabels _colours(AppLocalizations l10n) => ColorLabels(
    grid: l10n.editorColourGrid,
    spectrum: l10n.editorColourSpectrum,
    sliders: l10n.editorColourSliders,
    red: l10n.editorColourRed,
    green: l10n.editorColourGreen,
    blue: l10n.editorColourBlue,
    opacity: l10n.editorColourOpacity,
    hex: l10n.editorColourHex,
    eyedropper: l10n.editorColourEyedropper,
    done: l10n.editorColourDone,
    cancel: l10n.editorColourCancel,
    close: l10n.editorColourClose,
    color: l10n.editorColourColor,
  );

  static const List<String> _typefaces = [
    'default',
    'italic',
    'serif',
    'condensed',
    'mono',
    'hand',
  ];

  static EditorDrawLabels _draw(AppLocalizations l10n) => EditorDrawLabels(
    pen: l10n.editorDrawPen,
    marker: l10n.editorDrawMarker,
    neon: l10n.editorDrawNeon,
    arrowBrush: l10n.editorDrawArrowBrush,
    eraser: l10n.editorDrawEraser,
    blur: l10n.editorDrawBlur,
    size: l10n.editorDrawSize,
    colour: l10n.editorDrawColour,
    clear: l10n.editorDrawClear,
    clearText: l10n.editorDrawClearText,
    addShape: l10n.editorDrawAddShape,
    rectangle: l10n.editorDrawRectangle,
    ellipse: l10n.editorDrawEllipse,
    star: l10n.editorDrawStar,
    bubble: l10n.editorDrawBubble,
    arrow: l10n.editorDrawArrow,
    filled: l10n.editorDrawFilled,
    addText: l10n.editorDrawAddText,
    textHint: l10n.editorDrawTextHint,
    emoji: l10n.editorDrawEmoji,
    keyboard: l10n.editorDrawKeyboard,
    style: l10n.editorDrawStyle,
    styleFilled: l10n.editorDrawStyleFilled,
    styleSemi: l10n.editorDrawStyleSemi,
    styleFramed: l10n.editorDrawStyleFramed,
    stylePlain: l10n.editorDrawStylePlain,
    typeface: l10n.editorDrawTypeface,
    typefaces: {
      for (final typeface in _typefaces)
        TypefaceKey(typeface): l10n.editorTypeface(
          typeface == 'default' ? 'regular' : typeface,
        ),
    },
    align: l10n.editorDrawAlign,
    alignStart: l10n.editorDrawAlignStart,
    alignCenter: l10n.editorDrawAlignCenter,
    alignEnd: l10n.editorDrawAlignEnd,
    sticker: l10n.editorDrawSticker,
    photo: l10n.editorDrawPhoto,
    menu: l10n.editorDrawMenu,
    back: l10n.editorDrawBack,
    delete: l10n.editorDrawDelete,
    edit: l10n.editorDrawEdit,
    flip: l10n.editorDrawFlip,
    bringForward: l10n.editorDrawBringForward,
    duplicate: l10n.editorDrawDuplicate,
  );
}
