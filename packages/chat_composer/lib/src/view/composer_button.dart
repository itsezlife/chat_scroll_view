import 'package:chat_composer/src/view/composer_metrics.dart';
import 'package:chat_composer/src/view/composer_primary_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A square hit target with one chrome icon: the face of every composer
/// action and of the header's dismiss control.
///
/// It never takes focus from the field on a pointer tap, so pressing it
/// leaves the caret and the keyboard where they were, and it is part of the
/// field's tap region, so a desktop field (which lets go of its focus on a
/// mouse press outside that region) keeps it too; keyboard users reach it
/// through traversal and activate it with Enter or Space. A [primary] button
/// is drawn in its [primaryStyle]: a filled disc, or the bare accent glyph.
///
/// A press answers as the platform family's composer does
/// ([ChromeInkKind.forPlatform]): on Android a ripple in a disc of
/// [inkRadius] in the list selector colour ([inkAlpha] of the composer's
/// text), and a [primary] button bounces instead; on iOS the glyph dims to
/// `ChromeInkTiming.glyphDimOpacity` at once and comes back over
/// `ChromeInkTiming.glyphRestore` (a [primary] button bounces); on a desktop
/// every button, the primary too, takes the pointer ripple in the same disc,
/// its hover being the glyph's colour, not a fill.
class ComposerButton extends StatefulWidget {
  /// A button showing [icon], announced as [semanticLabel].
  const ComposerButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.semanticHint,
    this.enabled = true,
    this.primary = false,
    this.active = false,
    this.primaryStyle = ComposerPrimaryStyle.disc,
    this.discDiameter = ComposerMetrics.primaryDiscDiameter,
    this.fill,
    this.onFill,
    this.iconSize = ComposerMetrics.actionIconSize,
    this.width = ComposerMetrics.actionSize,
    this.height = ComposerMetrics.actionSize,
    this.text,
    this.onPointerDown,
    this.showsPress = true,
    super.key,
  });

  /// Text drawn in place of the [icon] (slow mode's countdown on the send
  /// button), in the glyph's colour; null draws the icon.
  final String? text;

  /// The semantic icon.
  final ChromeIconId icon;

  /// What assistive technology announces.
  final String semanticLabel;

  /// What assistive technology adds after the label, such as why the
  /// action is not available; null for none.
  final String? semanticHint;

  /// Called on tap, click or keyboard activation; ignored when not
  /// [enabled].
  final VoidCallback? onTap;

  /// Told of a pointer's down on the button, for one that takes the raw
  /// pointer in place of [onTap]; ignored when not [enabled]. Whoever hears
  /// it follows the pointer from there.
  final ValueChanged<PointerDownEvent>? onPointerDown;

  /// Whether a button with [onPointerDown] shows the press.
  final bool showsPress;

  /// Whether the button reacts; a disabled one is dimmed.
  final bool enabled;

  /// Whether the button is drawn emphasised, in [primaryStyle].
  final bool primary;

  /// How a [primary] button is drawn.
  final ComposerPrimaryStyle primaryStyle;

  /// Diameter of the disc behind a [primary] glyph in the disc style.
  final double discDiameter;

  /// Disc colour of a [primary] disc, in place of the send colour. A button
  /// given one is not dimmed when it cannot act: the host draws that state
  /// itself.
  final Color? fill;

  /// Glyph colour on [fill], in place of the on-send colour.
  final Color? onFill;

  /// Whether the button is in its active state: the glyph takes the accent
  /// colour and the button is announced as selected. A [primary] button
  /// already is the accent.
  final bool active;

  /// Size of the glyph.
  final double iconSize;

  /// Hit target width.
  final double width;

  /// Hit target height.
  final double height;

  /// Radius of the disc a press ripples in, around the button's centre.
  static const double inkRadius = 20;

  /// Alpha of the press ripple over the composer's text colour (the list
  /// selector's).
  static const int inkAlpha = 0x0F;

  @override
  State<ComposerButton> createState() => _ComposerButtonState();
}

class _ComposerButtonState extends State<ComposerButton>
    with SingleTickerProviderStateMixin {
  static const _activate = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  static const double _disabledOpacity = 0.4;

  var _focusHighlight = false;
  var _hovered = false;

  // How far the glyph is back from an iOS press: 0 dimmed, 1 at rest.
  late final AnimationController _glyph = AnimationController(
    vsync: this,
    value: 1,
    duration: ChromeInkTiming.glyphRestore,
  );
  late final Animation<double> _glyphOpacity = Tween<double>(
    begin: ChromeInkTiming.glyphDimOpacity,
    end: 1,
  ).chain(CurveTween(curve: Curves.easeInOut)).animate(_glyph);

  bool get _active => _tappable || _takesPointer;
  bool get _tappable => widget.enabled && widget.onTap != null;
  bool get _takesPointer => widget.enabled && widget.onPointerDown != null;

  @override
  void dispose() {
    _glyph.dispose();
    super.dispose();
  }

  static void _noTap() {}

  void _onHighlight(bool shown) {
    final instant =
        (ChromeMotionScope.maybeOf(context) ?? ChromeMotionData.standard)
            .speed
            .isInstant;
    if (shown) {
      _glyph.value = 0;
    } else if (instant) {
      _glyph.value = 1;
    } else {
      _glyph.animateTo(1).ignore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.actionOf(context);
    final own = widget.fill != null;
    final dim = _active || own ? 1.0 : _disabledOpacity;
    // A mouse over a button that would act turns its glyph to the hover
    // colour; the accent of an active button
    // and the send disc keep their own.
    final disc =
        widget.primary && widget.primaryStyle == ComposerPrimaryStyle.disc;
    final base = switch ((widget.primary, widget.active)) {
      (true, _) => disc ? widget.onFill ?? tokens.onSend : tokens.send,
      (false, true) => tokens.send,
      (false, false) => _active && _hovered ? tokens.iconHover : tokens.icon,
    };
    final glyph = base.withValues(alpha: base.a * dim);
    final face = Stack(
      alignment: Alignment.center,
      children: [
        if (disc)
          Container(
            width: widget.discDiameter,
            height: widget.discDiameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (widget.fill ?? tokens.send).withValues(
                alpha: (widget.fill ?? tokens.send).a * dim,
              ),
            ),
          )
        else if (_focusHighlight)
          Container(
            width: ComposerMetrics.primaryDiscDiameter,
            height: ComposerMetrics.primaryDiscDiameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tokens.floatingSelectedFill,
            ),
          ),
        FadeTransition(
          opacity: _glyphOpacity,
          child: switch (widget.text) {
            final text? => Text(
              text,
              maxLines: 1,
              softWrap: false,
              style: ChromeTypography.of(context).copyWith(
                fontSize: ComposerMetrics.countdownFontSize,
                fontWeight: FontWeight.w600,
                color: glyph,
                // Digits of one width, so the text does not shift as they
                // count down.
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            null => AnimatedChromeIcon(
              widget.icon,
              size: widget.iconSize,
              color: glyph,
            ),
          },
        ),
      ],
    );
    final tap = _tappable ? widget.onTap : null;
    // A raw press is shown as a tap's is, and taps nothing.
    final pressOnly = !_tappable && _takesPointer && widget.showsPress;
    final box = SizedBox(
      width: widget.width,
      height: widget.height,
      child: face,
    );
    final kind = ChromeInkKind.forPlatform(defaultTargetPlatform);
    // A primary button on a touch platform bounces; every other press is
    // the ink's. One tree for both, each part idle when the other takes the
    // press: a button that turns primary with its icon (voice to send) keeps
    // its glyph, which then morphs from the one icon to the other.
    final bounces = widget.primary && kind != ChromeInkKind.pointer;
    final highlight = kind == ChromeInkKind.highlight;
    final pressable = ChromeInk(
      kind: kind,
      color: highlight
          // The press is the glyph's dim, not a fill.
          ? const Color(0x00000000)
          : ChromeThemeScope.composerOf(
              context,
            ).text.withAlpha(ComposerButton.inkAlpha),
      circleRadius: highlight ? null : ComposerButton.inkRadius,
      onTap: bounces ? null : tap,
      yieldsTap: pressOnly && !bounces,
      onHighlightChanged: highlight ? _onHighlight : null,
      child: ScalePressable(
        onPressed: switch (bounces) {
          true when pressOnly => _noTap,
          true => tap,
          false => null,
        },
        child: box,
      ),
    );
    return Semantics(
      container: true,
      button: true,
      focusable: _tappable,
      enabled: _active,
      // Null, not false: an inactive button is not a selectable one.
      selected: widget.active ? true : null,
      label: widget.semanticLabel,
      hint: widget.semanticHint,
      onTap: tap,
      excludeSemantics: true,
      // Inside the semantics, so the button's own node stays its root.
      child: TextFieldTapRegion(
        child: FocusableActionDetector(
          enabled: _tappable,
          mouseCursor: _active ? SystemMouseCursors.click : MouseCursor.defer,
          shortcuts: _activate,
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap?.call();
                return null;
              },
            ),
          },
          onShowFocusHighlight: (show) =>
              setState(() => _focusHighlight = show),
          // A region of its own, not the detector's hover highlight: that one
          // is reported only while the framework's highlight mode is the
          // traditional one, which a touch-first platform with a mouse
          // attached has not entered.
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            // Always there, so an action that turns from a tap to a raw one
            // keeps its glyph, which then morphs.
            child: Listener(
              onPointerDown: _takesPointer ? widget.onPointerDown : null,
              child: pressable,
            ),
          ),
        ),
      ),
    );
  }
}
