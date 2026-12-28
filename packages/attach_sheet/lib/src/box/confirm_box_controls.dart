import 'dart:async';
import 'dart:math' as math;

import 'package:attach_sheet/src/box/confirm_box_controller.dart';
import 'package:attach_sheet/src/host/attach_caption_popup.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/panel/attach_send_controller.dart';
import 'package:attach_sheet/src/policy/confirm_box_part_styles.dart';
import 'package:attach_sheet/src/policy/confirm_box_style.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';

/// What the parts of one box share: its state and its colours of this frame.
class ConfirmBoxScope extends InheritedWidget {
  /// Over the parts of [box].
  const ConfirmBoxScope({
    required this.box,
    required this.colors,
    required this.clock,
    required super.child,
    super.key,
  });

  /// The box's state.
  final ConfirmBoxController box;

  /// Its colours.
  final ConfirmBoxColors colors;

  /// Moves the particles over its hidden pictures: its own, since a host holds
  /// the chat's still under it.
  final MediaSpoilerClock clock;

  /// The scope over [context].
  static ConfirmBoxScope of(BuildContext context) =>
      switch (context.dependOnInheritedWidgetOfExactType<ConfirmBoxScope>()) {
        final scope? => scope,
        null => throw StateError('No confirm box over $context.'),
      };

  /// Shows a menu of the box, which has the keys while it is up.
  static Future<void> menu(
    BuildContext context, {
    required Rect anchor,
    required List<AttachMenuEntry> entries,
    ChromeMenuLook look = AttachMenu.overflowLook,
    ChromeMenuEntry? heading,
  }) => over(context, () {
    final shown = AttachMenu.show(
      context,
      anchor: anchor,
      entries: entries,
      look: look,
      heading: heading,
    );
    // A menu is no route, and takes the keys only when the page under it has
    // let go of them as a whole.
    FocusScope.of(context).unfocus();
    return shown;
  });

  /// Runs [show] (a dialog, the editor). Once it is gone the caption has the
  /// keys again, unless something else is over the box by then.
  static Future<void> over(
    BuildContext context,
    Future<void> Function() show,
  ) async {
    await show();
    if (!context.mounted) return;
    final box = context.getInheritedWidgetOfExactType<ConfirmBoxScope>()?.box;
    if (box == null || !box.isOpen) return;
    if (box.style.footer != ConfirmBoxFooter.line) return;
    if (!(ModalRoute.isCurrentOf(context) ?? false)) return;
    box.panel.caption.focusNode.requestFocus();
  }

  // The view builds the scope anew for every change of the selection and the
  // options, which the parts show.
  @override
  bool updateShouldNotify(ConfirmBoxScope oldWidget) => true;
}

/// The rect of the widget [context] belongs to, on the screen.
extension ConfirmBoxAnchor on BuildContext {
  /// Where a menu of this widget opens from.
  Rect get globalRect => switch (findRenderObject()) {
    final RenderBox box => box.localToGlobal(Offset.zero) & box.size,
    _ => Rect.zero,
  };
}

/// The checkboxes under the previews.
class ConfirmBoxChecks extends StatelessWidget {
  /// The checkboxes of the box in scope.
  const ConfirmBoxChecks({super.key});

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final strings = ChromeStringsScope.attachOf(context);
    final shown = box.visibility;
    final options = box.panel.options.value;
    final edit = box.editStyle;
    final asDocuments =
        shown.asDocumentsCheckbox &&
        (edit == null || box.selection.limits.sendAsFileAllowed);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (shown.groupCheckbox)
          _Check(
            id: const ValueKey('confirm-box-group'),
            label: strings.groupItems,
            value: options.grouped,
            onChanged: (v) => box.grouped = v,
          ),
        if (asDocuments)
          _Check(
            id: const ValueKey('confirm-box-as-documents'),
            label: box.selection.length == 1
                ? strings.box.sendAsDocument
                : strings.sendAsDocuments,
            value: options.asFiles,
            onChanged: (v) => box.asFiles = v,
          ),
        if (shown.remember && edit == null)
          _Check(
            id: const ValueKey('confirm-box-remember'),
            label: strings.remember,
            value: box.remember.value,
            onChanged: (v) => box.remember.value = v,
          ),
        if (asDocuments && edit != null) SizedBox(height: edit.checkBottom),
      ],
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({
    required this.id,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Key id;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.check;
    final tick = style.tick.withSpeed(ChromeMotionScope.of(context).speed);
    // The press reaches around the box and its words without moving them.
    return Padding(
      padding: EdgeInsets.only(top: style.skip - style.ink),
      child: Transform.translate(
        offset: Offset(
          Directionality.of(context) == TextDirection.rtl
              ? style.ink
              : -style.ink,
          0,
        ),
        child: SizedBox(
          height: style.side + style.ink,
          child: OverflowBox(
            alignment: AlignmentDirectional.topStart,
            maxHeight: style.side + 2 * style.ink,
            child: Semantics(
              checked: value,
              child: ChromeInk(
                key: id,
                color: value ? colors.accentPress : colors.press,
                borderRadius: BorderRadius.circular(style.radius + style.ink),
                onTap: () => onChanged(!value),
                child: Padding(
                  padding: EdgeInsets.all(style.ink),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: value ? 1 : 0),
                        duration: tick.duration,
                        curve: tick.curve,
                        builder: (context, t, _) => _mark(style, colors, t),
                      ),
                      SizedBox(width: style.gap),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ChromeTypography.of(
                            context,
                          ).copyWith(color: colors.title).merge(style.label),
                        ),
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

  static Widget _mark(
    ConfirmBoxCheckStyle style,
    ConfirmBoxColors colors,
    double t,
  ) => Container(
    width: style.side,
    height: style.side,
    decoration: BoxDecoration(
      color: colors.accent.withValues(alpha: colors.accent.a * t),
      borderRadius: BorderRadius.circular(style.radius),
      border: Border.all(
        color: Color.lerp(colors.line, colors.accent, t)!,
        width: style.line,
      ),
    ),
    child: t == 0
        ? null
        : Opacity(
            opacity: t,
            child: ChromeIcon(
              ChromeIconId.confirm,
              size: style.tickSize,
              color: colors.onAccent,
            ),
          ),
  );
}

/// The caption on a line: a hint that goes up as the field is typed in, the
/// emoji button at its end and, past the limit, how far.
class ConfirmBoxField extends StatefulWidget {
  /// The caption of the box in scope.
  const ConfirmBoxField({super.key});

  @override
  State<ConfirmBoxField> createState() => _ConfirmBoxFieldState();
}

class _ConfirmBoxFieldState extends State<ConfirmBoxField> {
  AttachSendController? _panel;
  // Whether a refused send still marks the field.
  bool _isRefused = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final panel = ConfirmBoxScope.of(context).box.panel;
    if (identical(panel, _panel)) return;
    _forget();
    _panel = panel;
    panel.refusals.addListener(_refused);
    panel.caption.text.addListener(_typed);
  }

  void _forget() {
    _panel?.refusals.removeListener(_refused);
    _panel?.caption.text.removeListener(_typed);
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  void _refused() => setState(() => _isRefused = true);

  void _typed() {
    if (_isRefused) setState(() => _isRefused = false);
  }

  @override
  Widget build(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.field;
    final caption = box.panel.caption;
    final strings = ChromeStringsScope.attachOf(context);
    final face = ChromeTypography.of(context);
    final change = style.change.withSpeed(ChromeMotionScope.of(context).speed);
    final popup = box.popup;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: style.minHeight,
        maxHeight: style.maxHeight,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: box.panel.captionTapped,
        child: Stack(
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([caption.text, caption.focusNode]),
              builder: (context, _) {
                final isActive = caption.focusNode.hasFocus;
                final isRaised = isActive || caption.text.text.isNotEmpty;
                final active = _isRefused ? colors.over : colors.accent;
                return Positioned.fill(
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: TweenAnimationBuilder<Offset>(
                        // Both parts follow the field from where they are.
                        tween: Tween(
                          end: Offset(isRaised ? 1 : 0, isActive ? 1 : 0),
                        ),
                        duration: change.duration,
                        curve: change.curve,
                        builder: (context, at, _) => _decoration(
                          style,
                          colors,
                          hint: strings.captionPlaceholder,
                          face: face,
                          active: active,
                          raised: at.dx,
                          focused: _isRefused ? 1 : at.dy,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: style.padding,
              child: Semantics(
                label: strings.captionPlaceholder,
                child: _AccentCaret(
                  color: colors.accent,
                  selection: colors.selection,
                  child: ComposerFormField(
                    key: const ValueKey('attach-caption'),
                    controller: caption,
                    decoration: const InputDecoration.collapsed(hintText: null),
                    style: face
                        .copyWith(
                          color: colors.title,
                          textBaseline: TextBaseline.alphabetic,
                        )
                        .merge(style.text),
                    minLines: 1,
                    onTap: box.panel.captionTapped,
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: style.emojiTop,
              end: 0,
              width: style.emoji,
              child: Column(
                children: [
                  if (popup != null)
                    popup.wrapButton(context, _EmojiButton(popup: popup)),
                  _OverLimit(panel: box.panel, style: style, colors: colors),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _decoration(
    ConfirmBoxFieldStyle style,
    ConfirmBoxColors colors, {
    required String hint,
    required TextStyle face,
    required Color active,
    required double raised,
    required double focused,
  }) => Stack(
    children: [
      PositionedDirectional(
        start: style.padding.start,
        end: style.padding.end,
        top: style.padding.top - style.hintRise * raised,
        child: Transform.scale(
          scale: 1 - (1 - style.hintScale) * raised,
          alignment: AlignmentDirectional.topStart.resolve(TextDirection.ltr),
          child: Text(
            hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: face
                .copyWith(color: Color.lerp(colors.muted, active, focused))
                .merge(style.hint),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: style.line,
        child: ColoredBox(color: colors.line),
      ),
      if (focused > 0)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: style.activeLine,
          child: ColoredBox(
            color: active.withValues(alpha: active.a * focused),
          ),
        ),
    ],
  );
}

class _EmojiButton extends StatelessWidget {
  const _EmojiButton({required this.popup});

  final AttachCaptionPopup popup;

  @override
  Widget build(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.field;
    return Semantics(
      button: true,
      label: ChromeStringsScope.of(context).composer.showPanelAction,
      child: ChromeInk(
        key: const ValueKey('confirm-box-emoji'),
        color: colors.press,
        circleRadius: style.emoji / 2,
        onTap: popup.toggle,
        child: SizedBox.square(
          dimension: style.emoji,
          child: Center(
            child: ValueListenableBuilder<bool>(
              valueListenable: popup.isOpen,
              builder: (context, isOpen, _) => ChromeIcon(
                ChromeIconId.emoji,
                size: style.emojiIcon,
                color: isOpen ? colors.accent : colors.icon,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverLimit extends StatelessWidget {
  const _OverLimit({
    required this.panel,
    required this.style,
    required this.colors,
  });

  final AttachSendController panel;
  final ConfirmBoxFieldStyle style;
  final ConfirmBoxColors colors;

  static const int _most = 999;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: panel.caption.text,
    builder: (context, _) {
      final over = panel.caption.length - panel.captionLimit;
      if (over <= 0) return const SizedBox.shrink();
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '−${math.min(over, _most)}',
          key: const ValueKey('confirm-box-over'),
          style: ChromeTypography.of(
            context,
          ).copyWith(color: colors.over).merge(style.counter),
        ),
      );
    },
  );
}

/// Why the edited message was not saved, under its caption. Its line is there
/// without an error too: the buttons stay where they are.
class ConfirmBoxError extends StatelessWidget {
  /// The error of the box in scope.
  const ConfirmBoxError({super.key});

  @override
  Widget build(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.editStyle;
    if (style == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: style.errorTop),
      child: ValueListenableBuilder(
        valueListenable: box.error,
        builder: (context, words, _) => Semantics(
          liveRegion: true,
          child: Text(
            words?.call(ChromeStringsScope.attachOf(context)) ?? '',
            key: const ValueKey('confirm-box-error'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ChromeTypography.of(
              context,
            ).copyWith(color: colors.over).merge(style.error),
          ),
        ),
      ),
    );
  }
}

/// Add at the start; cancel and send at the end.
class ConfirmBoxButtons extends StatelessWidget {
  /// The buttons of the box in scope; [onCancel] closes it.
  const ConfirmBoxButtons({required this.onCancel, super.key});

  /// Cancel's.
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final strings = ChromeStringsScope.attachOf(context);
    final style = box.style.buttons;
    final add = box.selection.limits.singleSelect ? null : strings.addItems;
    final submit = box.submit;
    final labels = [?add, strings.cancelAction, submit.label(strings)];
    return Padding(
      padding: style.padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final widths = _shared([
            for (final label in labels) _TextButton.widthOf(context, label),
          ], constraints.maxWidth - style.gap * (labels.length - 1));
          final [...first, cancel, send] = widths;
          return Row(
            children: [
              if (add != null)
                SizedBox(
                  width: first.single,
                  child: _TextButton(
                    key: const ValueKey('confirm-box-add'),
                    label: add,
                    onTap: () => unawaited(box.pickAndAdd()),
                  ),
                ),
              const Spacer(),
              SizedBox(
                width: cancel,
                child: _TextButton(
                  key: const ValueKey('confirm-box-cancel'),
                  label: strings.cancelAction,
                  onTap: onCancel,
                ),
              ),
              SizedBox(width: style.gap),
              SizedBox(
                width: send,
                child: Builder(
                  builder: (context) => _TextButton(
                    key: const ValueKey('attach-send'),
                    label: submit.label(strings),
                    onTap: submit.run,
                    onMenu: submit.hasMenu
                        ? () => _openMenu(context, box)
                        : null,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // [wanted] where they fit into [room]; else the widest give way first, down
  // to one width.
  static List<double> _shared(List<double> wanted, double room) {
    var left = room;
    var limit = double.infinity;
    final sorted = [...wanted]..sort();
    for (final (index, width) in sorted.indexed) {
      final share = left / (sorted.length - index);
      if (width > share) {
        limit = math.max(0, share);
        break;
      }
      left -= width;
    }
    return [for (final width in wanted) math.min(width, limit)];
  }

  static void _openMenu(BuildContext context, ConfirmBoxController box) {
    final entries = AttachMenu.sendEntries(context, box.panel);
    if (entries.isEmpty) return;
    unawaited(
      ConfirmBoxScope.menu(
        context,
        anchor: context.globalRect,
        look: AttachMenu.sendLook,
        entries: entries,
      ),
    );
  }
}

class _TextButton extends StatelessWidget {
  const _TextButton({
    required this.label,
    required this.onTap,
    this.onMenu,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onMenu;

  static TextStyle _wordOf(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    return ChromeTypography.of(
      context,
    ).copyWith(color: colors.accent).merge(box.style.buttons.label);
  }

  /// The width of a button that shows the whole of [label].
  static double widthOf(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: _wordOf(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble() +
        2 * ConfirmBoxScope.of(context).box.style.buttons.sides;
  }

  @override
  Widget build(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.buttons;
    return Semantics(
      button: true,
      child: GestureDetector(
        onSecondaryTap: onMenu,
        onLongPress: onMenu,
        excludeFromSemantics: onMenu == null,
        child: ChromeInk(
          color: colors.accentPress,
          hoverColor: colors.accentHover,
          borderRadius: BorderRadius.circular(style.radius),
          onTap: onTap,
          child: Container(
            height: style.height,
            padding: EdgeInsets.symmetric(horizontal: style.sides),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _wordOf(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The scrolling previews with a line at each edge there is more behind, and
/// the box's scrollbar.
class ConfirmBoxList extends StatefulWidget {
  /// [child], scrolled in the box in scope.
  const ConfirmBoxList({required this.padding, required this.child, super.key});

  /// The space at the sides of [child].
  final EdgeInsets padding;

  /// The previews.
  final Widget child;

  @override
  State<ConfirmBoxList> createState() => _ConfirmBoxListState();
}

class _ConfirmBoxListState extends State<ConfirmBoxList> {
  final ScrollController _$scroll = ScrollController();
  ({bool above, bool below}) _more = (above: false, below: false);
  bool _isOverBar = false;

  @override
  void dispose() {
    _$scroll.dispose();
    super.dispose();
  }

  bool _measure(ScrollMetrics metrics) {
    final more = (
      above: metrics.extentBefore > 0,
      below: metrics.extentAfter > 0,
    );
    if (more != _more) {
      // Metrics may come during the layout.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _more = more);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.list;
    final speed = ChromeMotionScope.of(context).speed;
    Widget scrolled = SingleChildScrollView(
      key: const ValueKey('confirm-box-list'),
      controller: _$scroll,
      padding: widget.padding,
      child: widget.child,
    );
    if (style.bar > 0) {
      final hover = style.barHover.withSpeed(speed);
      final zone = style.bar + 2 * style.barInset;
      scrolled = MouseRegion(
        opaque: false,
        hitTestBehavior: HitTestBehavior.translucent,
        onHover: (event) {
          final isOver = switch (context.size) {
            final size? => event.localPosition.dx >= size.width - zone,
            null => false,
          };
          if (isOver != _isOverBar) setState(() => _isOverBar = isOver);
        },
        onExit: (_) => setState(() => _isOverBar = false),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _isOverBar ? 1 : 0),
          duration: hover.duration,
          curve: hover.curve,
          child: scrolled,
          builder: (context, t, child) => RawScrollbar(
            controller: _$scroll,
            thumbVisibility: true,
            trackVisibility: true,
            thickness: style.bar,
            crossAxisMargin: style.barInset,
            mainAxisMargin: style.barInset,
            radius: Radius.circular(style.barRadius),
            trackRadius: Radius.circular(style.barRadius),
            thumbColor: Color.lerp(colors.bar, colors.barHover, t),
            trackColor: Color.lerp(colors.track, colors.trackHover, t),
            trackBorderColor: const Color(0x00000000),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      );
    }
    final list = NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _measure(n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _measure(n.metrics),
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: scrolled,
        ),
      ),
    );
    if (style.edge <= 0) return list;
    final fade = style.edgeFade.withSpeed(speed);
    Widget edge(String key, {required bool shown}) => IgnorePointer(
      child: AnimatedOpacity(
        key: ValueKey(key),
        opacity: shown ? 1 : 0,
        duration: fade.duration,
        curve: fade.curve,
        child: SizedBox(
          height: style.edge,
          child: ColoredBox(color: colors.edge),
        ),
      ),
    );
    return Stack(
      children: [
        list,
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: edge('confirm-box-edge-top', shown: _more.above),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: edge('confirm-box-edge-bottom', shown: _more.below),
        ),
      ],
    );
  }
}

/// The caret, the selection and its handles of the fields in [child] in
/// the accent, whatever the app's theme gives them.
class _AccentCaret extends StatelessWidget {
  const _AccentCaret({
    required this.color,
    required this.selection,
    required this.child,
  });

  final Color color;
  final Color selection;
  final Widget child;

  @override
  Widget build(BuildContext context) => TextSelectionTheme(
    data: TextSelectionThemeData(
      cursorColor: color,
      selectionColor: selection,
      selectionHandleColor: color,
    ),
    child: child,
  );
}
