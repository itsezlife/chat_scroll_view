import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:attach_sheet/src/header/attach_selection_header.dart';
import 'package:attach_sheet/src/header/attach_selection_header_view.dart';
import 'package:attach_sheet/src/policy/attach_floating_header_style.dart';
import 'package:attach_sheet/src/policy/attach_selection_header_style.dart';
import 'package:attach_sheet/src/sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What the page under a floating header is doing.
@immutable
final class GalleryHeaderPage {
  /// A page.
  const GalleryHeaderPage({
    this.scroll = AttachHeaderScroll.top,
    this.switchingAlbum = false,
  });

  /// Where its content is scrolled.
  final AttachHeaderScroll scroll;

  /// Whether another album has just been chosen.
  final bool switchingAlbum;

  @override
  bool operator ==(Object other) =>
      other is GalleryHeaderPage &&
      other.scroll == scroll &&
      other.switchingAlbum == switchingAlbum;

  @override
  int get hashCode => Object.hash(scroll, switchingAlbum);
}

/// The stock floating header: glass buttons over the page, the count of the
/// selection and the album's name between them, and the fade the page's
/// content scrolls under, each by the state table of its style
/// ([AttachFloatingHeaderStyle.stateOf]).
class AttachFloatingHeader extends StatelessWidget {
  /// The header of [parts], over [page].
  const AttachFloatingHeader({
    required this.parts,
    required this.style,
    required this.page,
    required this.albumName,
    super.key,
  });

  /// What it is built from.
  final GalleryHeaderParts parts;

  /// Its measures, its motion and its state table.
  final AttachFloatingHeaderStyle style;

  /// The page under it.
  final ValueListenable<GalleryHeaderPage> page;

  /// The name of the album shown; null while there is none to choose.
  final String? albumName;

  // Back from the preview first (a switch still moving takes the press),
  // else the sheet closes as back would close it: asking first while
  // something is selected.
  void _lead(BuildContext context) {
    if (parts.header.handleBack()) return;
    unawaited(AttachSheetController.maybeOf(context)?.requestDismiss());
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const ValueKey('attach-floating-header'),
    height: math.max(style.height, style.edgeHeight),
    child: ListenableBuilder(
      listenable: Listenable.merge([parts.header, page]),
      builder: (context, _) {
        final header = parts.header.value;
        final page = this.page.value;
        final state = style.stateOf(
          previewing: header.previewing,
          count: header.count,
          hasAlbums: albumName != null,
          scroll: page.scroll,
          switchingAlbum: page.switchingAlbum,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: _Edge(style: style, edge: state.edge),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: style.top,
              height: style.button,
              child: _Title(
                parts: parts,
                style: style,
                state: state,
                name: albumName,
              ),
            ),
            PositionedDirectional(
              start: style.side,
              top: style.top,
              child: _LeadButton(
                style: style,
                lead: state.lead,
                onTap: () => _lead(context),
              ),
            ),
            PositionedDirectional(
              start: style.side + style.button + style.buttonGap,
              top: style.top,
              child: _Appear(
                key: const ValueKey('attach-floating-count'),
                style: style,
                shown: state.showsCount,
                builder: (context, opacity) => _Count(
                  parts: parts,
                  style: style,
                  value: header,
                  opacity: opacity,
                ),
              ),
            ),
            PositionedDirectional(
              end: style.side,
              top: style.top,
              child: _Appear(
                key: const ValueKey('attach-floating-more'),
                style: style,
                shown: state.showsMore && parts.hasOverflow,
                builder: (context, opacity) => GlassSurface(
                  material: GlassMaterial.button,
                  cornerRadius: style.button / 2,
                  opacity: opacity,
                  child: SizedBox.square(
                    dimension: style.button,
                    // The menu's dots lie along the header.
                    child: RotatedBox(quarterTurns: 1, child: parts.overflow),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

// The page's content fading out under the header.
class _Edge extends StatefulWidget {
  const _Edge({required this.style, required this.edge});

  final AttachFloatingHeaderStyle style;
  final AttachHeaderEdge edge;

  @override
  State<_Edge> createState() => _EdgeState();
}

class _EdgeState extends State<_Edge> {
  // The colour it leaves with, kept while it fades out.
  late bool _shaded = widget.edge == AttachHeaderEdge.shade;

  @override
  void didUpdateWidget(_Edge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _shaded = switch (widget.edge) {
      AttachHeaderEdge.none => _shaded,
      AttachHeaderEdge.plain => false,
      AttachHeaderEdge.shade => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final speed = ChromeMotionScope.of(context).speed;
    final near = style.edgeNear.withSpeed(speed);
    final away = style.edgeAway.withSpeed(speed);
    final tokens = ChromeThemeScope.attachOf(context);
    return IgnorePointer(
      child: AnimatedOpacity(
        key: const ValueKey('attach-floating-edge'),
        opacity: widget.edge == AttachHeaderEdge.none ? 0 : 1,
        duration: near.duration,
        curve: near.curve,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: style.edgeHeight,
            width: double.infinity,
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(
                end: _shaded ? style.edgeShade : tokens.background,
              ),
              duration: away.duration,
              curve: away.curve,
              builder: (context, color, _) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [for (final (at, _) in style.edgeFade) at],
                    colors: [
                      for (final (_, strength) in style.edgeFade)
                        color!.withValues(
                          alpha: color.a * style.edgeOpacity * strength,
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

// The album's name with its list, in the middle.
class _Title extends StatefulWidget {
  const _Title({
    required this.parts,
    required this.style,
    required this.state,
    required this.name,
  });

  final GalleryHeaderParts parts;
  final AttachFloatingHeaderStyle style;
  final AttachFloatingHeaderState state;
  final String? name;

  @override
  State<_Title> createState() => _TitleState();
}

class _TitleState extends State<_Title> with SingleTickerProviderStateMixin {
  // From the name before ([_before]) to the one now.
  late final AnimationController _$change = AnimationController(
    vsync: this,
    value: 1,
  );
  String? _before;

  @override
  void didUpdateWidget(_Title oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name == widget.name) return;
    _before = oldWidget.name;
    final spec = widget.style.titleChange.withSpeed(
      ChromeMotionScope.of(context).speed,
    );
    _$change.duration = spec.duration;
    unawaited(_$change.forward(from: 0));
  }

  @override
  void dispose() {
    _$change.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final state = widget.state;
    final speed = ChromeMotionScope.of(context).speed;
    final change = style.titleChange.withSpeed(speed);
    final shade = style.titleShade.withSpeed(speed);
    return IgnorePointer(
      ignoring: !state.showsTitle || !state.titleEnabled,
      child: AnimatedOpacity(
        key: const ValueKey('attach-floating-title'),
        opacity: state.showsTitle ? 1 : 0,
        duration: change.duration,
        curve: change.curve,
        child: Transform.translate(
          offset: Offset(0, -style.titleRise),
          child: Center(
            child: ConstrainedBox(
              // The name, the arrow after it and the room round them.
              constraints: BoxConstraints(
                maxWidth: style.titleMaxWidth + style.titleRoom,
              ),
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(
                  end: state.edge == AttachHeaderEdge.shade
                      ? style.titleOnShade
                      : ChromeThemeScope.paletteOf(context).onSurface,
                ),
                duration: shade.duration,
                curve: shade.curve,
                builder: (context, color, _) {
                  final text = ChromeTypography.of(context).copyWith(
                    color: color,
                    fontSize: style.titleSize,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  );
                  return AnimatedBuilder(
                    animation: _$change,
                    child: widget.parts.titleIn(context, text),
                    builder: (context, title) => Stack(
                      alignment: Alignment.center,
                      children: [
                        if (_before case final before? when _$change.value < 1)
                          IgnorePointer(
                            child: ExcludeSemantics(
                              child: Opacity(
                                opacity: 1 - _$change.value,
                                child: Text(
                                  before,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text,
                                ),
                              ),
                            ),
                          ),
                        Opacity(opacity: _$change.value, child: title),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LeadButton extends StatelessWidget {
  const _LeadButton({
    required this.style,
    required this.lead,
    required this.onTap,
  });

  final AttachFloatingHeaderStyle style;
  final AttachHeaderLead lead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final strings = ChromeStringsScope.attachOf(context);
    final controls = style.controls.withSpeed(
      ChromeMotionScope.of(context).speed,
    );
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      label: switch (lead) {
        AttachHeaderLead.close => strings.closeSheet,
        AttachHeaderLead.back => strings.files.back,
      },
      child: GlassSurface(
        material: GlassMaterial.button,
        cornerRadius: style.button / 2,
        child: ChromeInk(
          key: const ValueKey('attach-floating-lead'),
          color: ChromeButtonInks.pressOf(palette),
          hoverColor: ChromeButtonInks.hoverOf(palette),
          circleRadius: style.button / 2,
          onTap: onTap,
          child: SizedBox.square(
            dimension: style.button,
            child: AnimatedSwitcher(
              duration: controls.duration,
              switchInCurve: controls.curve,
              switchOutCurve: controls.curve,
              child: Transform.flip(
                key: ValueKey(lead),
                flipX: rtl && lead == AttachHeaderLead.back,
                child: ChromeIcon(
                  switch (lead) {
                    AttachHeaderLead.close => ChromeIconId.close,
                    AttachHeaderLead.back => ChromeIconId.back,
                  },
                  size: style.iconSize,
                  color: palette.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// The count of the selection: a check and the number; a tap opens the
// selected-items preview.
class _Count extends StatefulWidget {
  const _Count({
    required this.parts,
    required this.style,
    required this.value,
    required this.opacity,
  });

  final GalleryHeaderParts parts;
  final AttachFloatingHeaderStyle style;
  final AttachSelectionHeaderValue value;
  final double opacity;

  @override
  State<_Count> createState() => _CountState();
}

class _CountState extends State<_Count> {
  // The number last shown, kept while the count leaves.
  late AttachSelectionHeaderValue _shown = widget.value;

  @override
  void didUpdateWidget(_Count oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value.count > 0) _shown = widget.value;
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final palette = ChromeThemeScope.paletteOf(context);
    final header = widget.parts.header;
    final opens = widget.parts.style.opensFrom(AttachPreviewEntry.header);
    return Semantics(
      button: opens,
      label: _shown.wordsIn(ChromeStringsScope.attachOf(context)),
      child: ExcludeSemantics(
        child: GlassSurface(
          material: GlassMaterial.button,
          cornerRadius: style.button / 2,
          opacity: widget.opacity,
          colors: ChromeThemeScope.glassOf(
            context,
          ).button.copyWith(tint: palette.accent, tintOpacity: 1),
          child: ChromeInk(
            key: const ValueKey('attach-floating-count-tap'),
            color: ChromeButtonInks.pressOnAccentOf(palette),
            hoverColor: ChromeButtonInks.hoverOnAccentOf(palette),
            borderRadius: BorderRadius.circular(style.button / 2),
            onTap: opens ? header.togglePreview : null,
            child: SizedBox(
              height: style.button,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: style.countTextStart,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(
                          start: style.countIconStart,
                        ),
                        child: OverflowBox(
                          maxWidth: style.countIconSize,
                          minWidth: style.countIconSize,
                          alignment: AlignmentDirectional.centerStart,
                          child: ChromeIcon(
                            ChromeIconId.confirm,
                            size: style.countIconSize,
                            color: palette.onAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                  ChromeCounterBadge(
                    count: math.max(1, _shown.count),
                    fill: palette.accent.withValues(alpha: 0),
                    height: style.button,
                    padding: 0,
                    minTextWidth: 0,
                    anchor: ChromeCounterAnchor.start,
                    textStyle: ChromeTypography.of(context).copyWith(
                      color: palette.onAccent,
                      fontSize: style.countSize,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  SizedBox(width: style.countTextEnd),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// A control growing in from the style's scale as it fades, and leaving the
// same way; gone while it is away. Glass fades itself, with no layer over it.
class _Appear extends StatelessWidget {
  const _Appear({
    required this.style,
    required this.shown,
    required this.builder,
    super.key,
  });

  final AttachFloatingHeaderStyle style;
  final bool shown;
  final Widget Function(BuildContext context, double opacity) builder;

  @override
  Widget build(BuildContext context) {
    final spec = style.controls.withSpeed(ChromeMotionScope.of(context).speed);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: shown ? 1 : 0),
      duration: spec.duration,
      curve: spec.curve,
      builder: (context, t, _) => t == 0
          ? const SizedBox.shrink()
          : IgnorePointer(
              ignoring: !shown,
              child: Transform.scale(
                scale: lerpDouble(style.controlScale, 1, t),
                child: builder(context, t.clamp(0, 1)),
              ),
            ),
    );
  }
}
