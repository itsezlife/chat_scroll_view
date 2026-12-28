import 'dart:async';

import 'package:chat_composer/src/spec/composer_header.dart';
import 'package:chat_composer/src/view/composer_button.dart';
import 'package:chat_composer/src/view/composer_edit_bar_style.dart';
import 'package:chat_composer/src/view/composer_metrics.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart' show PointerEnterEvent, PointerExitEvent;
import 'package:flutter/widgets.dart';

/// The strip a [ComposerHeader] draws: a glyph, two lines of text and a
/// dismiss control, or the host's own content for a suggestion.
///
/// Transparent, because it sits under the glass island; an opaque fill would
/// paint over the glass. Laid out with start and end edges, so it mirrors in
/// right-to-left text. The text is a live region, so assistive technology
/// reads a reply or an edit when it appears.
class ComposerHeaderStrip extends StatelessWidget {
  /// The strip for [header].
  const ComposerHeaderStrip({required this.header, super.key});

  /// What the strip shows.
  final ComposerHeader header;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.composerOf(context);
    final dismiss = header.onDismiss;
    if (header case ComposerHeader$Attachment(
      :final icon,
      :final title,
      :final removeLabel,
      :final onRemove,
    )) {
      return _AttachmentStrip(
        icon: icon,
        title: title,
        removeLabel: removeLabel,
        onRemove: onRemove,
      );
    }
    if (header case final ComposerHeader$LinkPreview link) {
      return _LinkPreviewStrip(header: link);
    }
    if (header case final ComposerHeader$Edit edit) {
      return _EditStrip(header: edit);
    }
    return SizedBox(
      height: ComposerMetrics.headerHeight,
      child: Row(
        children: [
          Expanded(child: _content(context, strings)),
          if (dismiss != null)
            ComposerButton(
              icon: ChromeIconId.close,
              semanticLabel: strings.dismissHeaderAction,
              onTap: dismiss,
              iconSize: _closeGlyph,
              width: ComposerMetrics.headerHeight,
              height: ComposerMetrics.headerHeight - 2,
            )
          else
            const SizedBox(width: _edgePad),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, ComposerStrings strings) =>
      switch (header) {
        ComposerHeader$Reply(:final name, :final preview) => _TextStrip(
          icon: ChromeIconId.reply,
          title: strings.replyTo(name),
          subtitle: preview,
        ),
        ComposerHeader$Forward(:final icon, :final title, :final preview) =>
          _TextStrip(icon: icon, title: title, subtitle: preview),
        // Drawn by strips of their own, which guard their taps.
        ComposerHeader$Edit() ||
        ComposerHeader$LinkPreview() => const SizedBox.shrink(),
        ComposerHeader$Suggestion(:final builder) => builder(context),
        ComposerHeader$Attachment() => const SizedBox.shrink(),
      };

  /// How tall the strip of [header] is.
  static double heightOf(ComposerHeader header) => switch (header) {
    ComposerHeader$Edit(:final style?) => style.height,
    _ => ComposerMetrics.headerHeight,
  };

  /// How long after an accepted tap a strip with something to open (a link
  /// preview, an edit) ignores the next one, on whatever it has to press, its
  /// dismiss control included: a burst of taps opens or dismisses once.
  static const Duration tapGuard = ChromeTapTiming.repeatGuard;

  static const double _edgePad = 12;
  static const double _glyph = 20;
  static const double _glyphGap = 10;
  static const double _closeGlyph = 22;
}

class _TextStrip extends StatelessWidget {
  const _TextStrip({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final ChromeIconId icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.composerOf(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: '$title, $subtitle',
      excludeSemantics: true,
      child: Row(
        children: [
          const SizedBox(width: ComposerHeaderStrip._edgePad),
          ChromeIcon(
            icon,
            size: ComposerHeaderStrip._glyph,
            color: tokens.replyLine,
          ),
          const SizedBox(width: ComposerHeaderStrip._glyphGap),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _titleStyle(context, tokens),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _subtitleStyle(context, tokens),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle _titleStyle(BuildContext context, ComposerTokens tokens) =>
    ChromeTypography.of(context).copyWith(
      color: tokens.replyName,
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.1,
    );

TextStyle _subtitleStyle(BuildContext context, ComposerTokens tokens) =>
    ChromeTypography.of(
      context,
    ).copyWith(color: tokens.replyText, fontSize: 13, height: 1.1);

/// The strip of a [ComposerHeader$LinkPreview]: a thumbnail or glyph, the
/// page's two lines, the dismiss control; a tap opens the host's options.
///
/// Both taps go through one time window ([ComposerHeaderStrip.tapGuard]):
/// without it a double tap on the cross would dismiss twice (the second
/// landing on whatever the host shows next), and one on the body would open
/// the options twice.
class _LinkPreviewStrip extends StatefulWidget {
  const _LinkPreviewStrip({required this.header});

  final ComposerHeader$LinkPreview header;

  @override
  State<_LinkPreviewStrip> createState() => _LinkPreviewStripState();
}

class _LinkPreviewStripState extends State<_LinkPreviewStrip> {
  Timer? _$guard;

  static const double _thumbnail = 34;

  bool _accept() {
    if (_$guard != null) return false;
    _$guard = Timer(ComposerHeaderStrip.tapGuard, () => _$guard = null);
    return true;
  }

  void _open() {
    final onOpen = widget.header.onOpen;
    if (onOpen == null || !_accept()) return;
    if (context.findRenderObject() case final RenderBox box
        when box.hasSize && box.attached) {
      onOpen(box.localToGlobal(Offset.zero) & box.size);
    }
  }

  // Whether an enter was reported, so a leave is reported once after it.
  bool _$hovered = false;

  void _hoverEntered(PointerEnterEvent event) {
    final onHover = widget.header.onHover;
    if (onHover == null ||
        ChromeInputClass.fromPointerKind(event.kind) !=
            ChromeInputClass.mouse) {
      return;
    }
    if (context.findRenderObject() case final RenderBox box
        when box.hasSize && box.attached) {
      _$hovered = true;
      onHover(box.localToGlobal(Offset.zero) & box.size);
    }
  }

  void _hoverExited(PointerExitEvent event) {
    if (!_$hovered) return;
    _$hovered = false;
    widget.header.onHover?.call(null);
  }

  void _dismiss() {
    final onDismiss = widget.header.onDismiss;
    if (onDismiss == null || !_accept()) return;
    onDismiss();
  }

  @override
  void dispose() {
    _$guard?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    final strings = ChromeStringsScope.composerOf(context);
    final tokens = ChromeThemeScope.composerOf(context);
    final thumbnail = switch ((header.page, header.thumbnail)) {
      (final page?, final builder?) when page.photo != null => builder(
        context,
        page,
        const Size.square(_thumbnail),
      ),
      _ => null,
    };
    final title = header.title;
    final preview = header.preview;
    final content = Row(
      children: [
        const SizedBox(width: ComposerHeaderStrip._edgePad),
        switch (thumbnail) {
          final thumbnail? => ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(4)),
            child: SizedBox.square(dimension: _thumbnail, child: thumbnail),
          ),
          null => ChromeIcon(
            header.icon,
            size: ComposerHeaderStrip._glyph,
            color: tokens.replyLine,
          ),
        },
        const SizedBox(width: ComposerHeaderStrip._glyphGap),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _titleStyle(context, tokens),
              ),
              const SizedBox(height: 2),
              Text(
                preview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _subtitleStyle(context, tokens),
              ),
            ],
          ),
        ),
      ],
    );
    final strip = SizedBox(
      height: ComposerMetrics.headerHeight,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              button: header.onOpen != null,
              label: '$title, $preview',
              excludeSemantics: true,
              onTap: header.onOpen == null ? null : _open,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: header.onOpen == null ? null : _open,
                child: content,
              ),
            ),
          ),
          if (header.onDismiss != null)
            ComposerButton(
              icon: ChromeIconId.close,
              semanticLabel: strings.dismissHeaderAction,
              onTap: _dismiss,
              iconSize: ComposerHeaderStrip._closeGlyph,
              width: ComposerMetrics.headerHeight,
              height: ComposerMetrics.headerHeight - 2,
            )
          else
            const SizedBox(width: ComposerHeaderStrip._edgePad),
        ],
      ),
    );
    if (header.onHover == null) return strip;
    return MouseRegion(
      onEnter: _hoverEntered,
      onExit: _hoverExited,
      child: strip,
    );
  }
}

/// The strip of a [ComposerHeader$Edit]: its lines, or its buttons in their
/// place, the time left and the dismiss control.
///
/// Every press goes through one time window ([ComposerHeaderStrip.tapGuard]):
/// each opens a surface over the chat, and two taps would open two, or open
/// one of an edit just dismissed.
class _EditStrip extends StatefulWidget {
  const _EditStrip({required this.header});

  final ComposerHeader$Edit header;

  @override
  State<_EditStrip> createState() => _EditStripState();
}

class _EditStripState extends State<_EditStrip> {
  static const double _firstLabel = 116;
  static const double _actionsStart = 4;

  Timer? _$guard;

  void _press(VoidCallback action) {
    if (_$guard != null) return;
    _$guard = Timer(ComposerHeaderStrip.tapGuard, () => _$guard = null);
    action();
  }

  @override
  void dispose() {
    _$guard?.cancel();
    super.dispose();
  }

  Widget _lines(BuildContext context) {
    final ComposerHeader$Edit(:preview, :onOpen) = widget.header;
    final title = ChromeStringsScope.composerOf(context).editingMessage;
    final lines = _TextStrip(
      icon: ChromeIconId.edit,
      title: title,
      subtitle: preview,
    );
    if (onOpen == null) return lines;
    return Semantics(
      container: true,
      liveRegion: true,
      button: true,
      label: '$title, $preview',
      excludeSemantics: true,
      onTap: () => _press(onOpen),
      child: TextFieldTapRegion(
        child: ChromeInk(
          color: _inkOf(context),
          onTap: () => _press(onOpen),
          child: lines,
        ),
      ),
    );
  }

  Widget _buttons() => Row(
    children: [
      const SizedBox(width: _actionsStart),
      for (final (index, action) in widget.header.actions.indexed)
        Flexible(
          child: _HeaderButton(
            action: action,
            onTap: () => _press(action.onTap),
            // The first gives way, so that the next is read whole.
            maxLabel: index == 0 && widget.header.actions.length > 1
                ? _firstLabel
                : double.infinity,
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final ComposerHeader$Edit(
      :onDismiss,
      :actions,
      :timeLeft,
      :style,
      :onMenu,
    ) = widget.header;
    final strings = ChromeStringsScope.composerOf(context);
    final strip = SizedBox(
      height: ComposerHeaderStrip.heightOf(widget.header),
      child: Row(
        children: [
          Expanded(
            child: switch (style) {
              _ when actions.isNotEmpty => _buttons(),
              final style? => _EditBar(
                header: widget.header,
                style: style,
                press: _press,
              ),
              null => _lines(context),
            },
          ),
          if (timeLeft != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: Text(
                strings.slowModeCountdown(timeLeft),
                maxLines: 1,
                style:
                    _subtitleStyle(
                          context,
                          ChromeThemeScope.composerOf(context),
                        )
                        .merge(style?.subtitle)
                        .copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
              ),
            ),
          if (onDismiss != null)
            ComposerButton(
              icon: ChromeIconId.close,
              semanticLabel: strings.dismissHeaderAction,
              onTap: () => _press(onDismiss),
              iconSize: style?.closeGlyph ?? ComposerHeaderStrip._closeGlyph,
              width: style?.height ?? ComposerMetrics.headerHeight,
              height: style?.height ?? ComposerMetrics.headerHeight - 2,
            )
          else
            const SizedBox(width: ComposerHeaderStrip._edgePad),
        ],
      ),
    );
    if (style == null || onMenu == null) return strip;
    return TextFieldTapRegion(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapUp: (details) =>
            _press(() => onMenu(details.globalPosition)),
        child: strip,
      ),
    );
  }
}

/// The bar of an edit with a style: a press on the picture edits it, one
/// anywhere else on the bar opens the message.
class _EditBar extends StatelessWidget {
  const _EditBar({
    required this.header,
    required this.style,
    required this.press,
  });

  final ComposerHeader$Edit header;
  final ComposerEditBarStyle style;
  final void Function(VoidCallback action) press;

  @override
  Widget build(BuildContext context) {
    final ComposerHeader$Edit(:preview, :onOpen, :media) = header;
    final tokens = ChromeThemeScope.composerOf(context);
    final title = ChromeStringsScope.composerOf(context).editingMessage;
    final text = ChromeTypography.of(context);
    final linesStart =
        style.contentStart +
        (media == null ? 0 : style.preview + style.previewGap);
    final lines = Row(
      children: [
        SizedBox(
          width: linesStart,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: EdgeInsetsDirectional.only(start: style.glyphInset),
              child: ChromeIcon(
                ChromeIconId.edit,
                size: style.glyph,
                color: tokens.replyLine,
              ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text
                    .merge(style.title)
                    .copyWith(color: tokens.replyName),
              ),
              SizedBox(height: style.lineGap),
              Text(
                preview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text
                    .merge(style.subtitle)
                    .copyWith(color: tokens.replyText),
              ),
            ],
          ),
        ),
      ],
    );
    final open = onOpen == null ? null : () => press(onOpen);
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          button: open != null,
          label: '$title, $preview',
          excludeSemantics: true,
          onTap: open,
          child: open == null
              ? lines
              : TextFieldTapRegion(
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: ChromeInk(
                      color: _inkOf(context),
                      onTap: open,
                      child: lines,
                    ),
                  ),
                ),
        ),
        if (media != null)
          PositionedDirectional(
            start: style.contentStart,
            top: (style.height - style.preview) / 2,
            width: style.preview,
            height: style.preview,
            child: _EditBarPicture(
              media: media,
              style: style,
              onTap: switch (media.onEdit) {
                final onEdit? => () => press(onEdit),
                null => null,
              },
            ),
          ),
      ],
    );
  }
}

/// The picture on the bar; under the pointer its veil gives way to a pencil.
class _EditBarPicture extends StatefulWidget {
  const _EditBarPicture({
    required this.media,
    required this.style,
    required this.onTap,
  });

  final ComposerEditMedia media;
  final ComposerEditBarStyle style;
  final VoidCallback? onTap;

  @override
  State<_EditBarPicture> createState() => _EditBarPictureState();
}

class _EditBarPictureState extends State<_EditBarPicture> {
  bool _isOver = false;

  void _setOver(bool isOver) {
    if (_isOver != isOver) setState(() => _isOver = isOver);
  }

  @override
  Widget build(BuildContext context) {
    final _EditBarPicture(:media, :style, :onTap) = widget;
    final picture = ExcludeSemantics(child: media.builder(context));
    final veil = switch (media.veil) {
      final veil? => ExcludeSemantics(child: veil(context)),
      null => null,
    };
    final corners = BorderRadius.circular(style.previewRadius);
    if (onTap == null) {
      return IgnorePointer(
        child: ClipRRect(
          borderRadius: corners,
          child: Stack(fit: StackFit.expand, children: [picture, ?veil]),
        ),
      );
    }
    final motion = style.hover.withSpeed(ChromeMotionScope.of(context).speed);
    return Semantics(
      container: true,
      button: true,
      label: media.label,
      onTap: onTap,
      child: TextFieldTapRegion(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => _setOver(true),
          onExit: (_) => _setOver(false),
          child: ClipRRect(
            borderRadius: corners,
            child: ChromeInk(
              color: style.pencilColor.withAlpha(0x33),
              borderRadius: corners,
              onTap: onTap,
              child: TweenAnimationBuilder(
                tween: Tween<double>(end: _isOver ? 1 : 0),
                duration: motion.duration,
                curve: motion.curve,
                child: ColoredBox(
                  color: style.cover,
                  child: Center(
                    child: ChromeIcon(
                      ChromeIconId.edit,
                      size: style.pencil,
                      color: style.pencilColor,
                    ),
                  ),
                ),
                builder: (context, over, cover) => Stack(
                  fit: StackFit.expand,
                  children: [
                    picture,
                    if (veil != null) Opacity(opacity: 1 - over, child: veil),
                    Opacity(opacity: over, child: cover),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _inkOf(BuildContext context) =>
    ChromeThemeScope.composerOf(context).replyName.withAlpha(0x19);

/// A glyph and a word on the strip, pressed as one.
class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.action,
    required this.onTap,
    required this.maxLabel,
  });

  static const double _inset = 3;
  static const double _pad = 12;
  static const double _glyph = 24;
  static const double _gap = 10;
  static const BorderRadius _corners = BorderRadius.all(Radius.circular(19));

  final ComposerHeaderAction action;
  final VoidCallback onTap;
  final double maxLabel;

  @override
  Widget build(BuildContext context) {
    final color = ChromeThemeScope.composerOf(context).replyName;
    return Semantics(
      container: true,
      button: true,
      label: action.label,
      excludeSemantics: true,
      onTap: onTap,
      child: TextFieldTapRegion(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: _inset),
          child: ChromeInk(
            color: _inkOf(context),
            borderRadius: _corners,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: _pad),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ChromeIcon(action.icon, size: _glyph, color: color),
                  const SizedBox(width: _gap),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxLabel),
                      child: Text(
                        action.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ChromeTypography.of(context).copyWith(
                          color: color,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AttachmentStrip extends StatelessWidget {
  const _AttachmentStrip({
    required this.icon,
    required this.title,
    required this.removeLabel,
    required this.onRemove,
  });

  final ChromeIconId icon;
  final String title;
  final String removeLabel;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.composerOf(context);
    return SizedBox(
      height: ComposerMetrics.headerHeight,
      child: Row(
        children: [
          const SizedBox(width: ComposerHeaderStrip._edgePad),
          ChromeIcon(
            icon,
            size: ComposerHeaderStrip._glyph,
            color: tokens.replyLine,
          ),
          const SizedBox(width: ComposerHeaderStrip._glyphGap),
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              label: title,
              excludeSemantics: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.replyName,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: removeLabel,
            excludeSemantics: true,
            onTap: onRemove,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: ComposerMetrics.headerHeight,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ComposerHeaderStrip._edgePad,
                    ),
                    child: Text(
                      removeLabel,
                      maxLines: 1,
                      style: TextStyle(
                        color: tokens.replyLine,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
