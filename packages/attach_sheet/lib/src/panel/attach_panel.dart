import 'dart:async';
import 'dart:math' as math;

import 'package:attach_sheet/src/host/attach_caption_dock.dart';
import 'package:attach_sheet/src/panel/attach_send_controller.dart';
import 'package:attach_sheet/src/policy/attach_panel_style.dart';
import 'package:attach_sheet/src/policy/attach_selection_header_style.dart';
import 'package:attach_sheet/src/sheet/attach_sheet.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mpx_ui/mpx_ui.dart'
    show LibraryAlbumCover, LibraryAlbumMenu, PresentedMenu;

/// The **attach panel**: the caption field and the counter send button.
///
/// One widget for every place a send is made: the sheet's bottom area, the
/// picker-mode viewer's bottom slot, the confirm box. A tap on Send sends; a
/// long press opens the send menu. Over the caption limit the field shakes
/// and nothing is sent.
class AttachCaptionBar extends StatefulWidget {
  /// The panel of [controller]; the send button grows from the policy's
  /// scale with [reveal] when given.
  const AttachCaptionBar({
    required this.controller,
    this.reveal,
    this.beforeSend,
    this.dock,
    this.caption,
    this.addMore,
    this.showsCount = true,
    super.key,
  });

  /// Whether Send carries the selection's count.
  final bool showsCount;

  /// The add-photo button leading the field while the keyboard is down
  /// (the camera's viewer: back to the camera for another shot); null for
  /// none. With the field focused, the keyboard up or the panel in its
  /// place, the panel button takes its place, and a tap on it is ignored.
  final VoidCallback? addMore;

  /// The field this bar edits: the panel's caption when null; the viewer's
  /// own field over the same text otherwise.
  final ComposerController? caption;

  /// The host's dock under this bar: its panel button leads the field and
  /// the field pads what the dock's place does not cover. Null: no button,
  /// and no pad (the bar's place pads the safe area).
  final AttachCaptionDock? dock;

  /// The panel's state.
  final AttachSendController controller;

  /// The caption text's inset from the pill's start while no button leads
  /// it: the pill's corner radius less the field's own end pad, so the hint
  /// starts as far in as it ends.
  static const double fieldStartInset =
      ComposerMetrics.islandRadius - ComposerMetrics.fieldEndPad;

  /// How long add-photo and the panel button take to fade in as they swap.
  static const Duration addMoreFade = Duration(milliseconds: 150);

  /// Runs before a tap on Send sends (the viewer selects the item it shows
  /// when nothing is selected).
  final VoidCallback? beforeSend;

  /// The panel coming in, 0 to 1; null for a panel that is just there.
  final Animation<double>? reveal;

  @override
  State<AttachCaptionBar> createState() => _AttachCaptionBarState();
}

class _AttachCaptionBarState extends State<AttachCaptionBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );

  AttachSendController get _send => widget.controller;
  ComposerController get _caption => widget.caption ?? _send.caption;

  @override
  void initState() {
    super.initState();
    _send.refusals.addListener(_refused);
    _send.caption.focusNode.addListener(_focused);
    _caption.focusNode.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(AttachCaptionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.caption ?? _send.caption;
    if (!identical(old, _caption)) {
      old.focusNode.removeListener(_focusChanged);
      _caption.focusNode.addListener(_focusChanged);
    }
  }

  // The add-photo button follows the field's focus.
  void _focusChanged() {
    if (widget.addMore != null && mounted) setState(() {});
  }

  // Whether the keyboard (or the panel in its place) is up or coming: the
  // field focused, the panel up, or the keyboard's inset showing.
  bool _keyboardUp(AttachCaptionDock? dock) =>
      _caption.focusNode.hasFocus ||
      (dock?.panelUp ?? false) ||
      MediaQuery.viewInsetsOf(context).bottom > 0;

  // A tap on add-photo while the caption is open does nothing.
  void _addMore(AttachCaptionDock? dock) {
    if (_keyboardUp(dock)) return;
    widget.addMore?.call();
  }

  @override
  void dispose() {
    _send.refusals.removeListener(_refused);
    _send.caption.focusNode.removeListener(_focused);
    _caption.focusNode.removeListener(_focusChanged);
    _$shake.dispose();
    super.dispose();
  }

  void _refused() => unawaited(_$shake.forward(from: 0));

  void _focused() {
    if (!_send.caption.focusNode.hasFocus) return;
    if (!_send.policy.expandsOnCaptionFocus) return;
    unawaited(AttachSheetController.maybeOf(context)?.expand());
  }

  // The chat's composer view over the caption, with the dock's panel
  // button leading it.
  Widget _composer(
    BuildContext context, {
    required AttachCaptionDock? dock,
    required double bottomPad,
  }) {
    final strings = ChromeStringsScope.attachOf(context);
    final composerStrings = ChromeStringsScope.of(context).composer;
    final from = _send.counterFrom;
    final panelUp = dock?.panelUp ?? false;
    final addMore = widget.addMore;
    // With add-photo, it and the panel button share the leading place: one
    // while the keyboard is down, the other while it is up, each fading in.
    final addPhotoShown = addMore != null && !_keyboardUp(dock);
    return ComposerView(
      key: const ValueKey('attach-caption'),
      controller: _caption,
      autofocus: false,
      onFieldTap: widget.caption == null
          ? _send.captionTapped
          : () => _send.fieldTapped(_caption, dock),
      onFieldPointerDown: dock?.onFieldPointerDown,
      onFieldPointerEnd: dock?.onFieldPointerEnd,
      safeAreaBottom: bottomPad,
      hintText: strings.captionPlaceholder,
      // With no button leading it, the hint keeps off the pill's round
      // start.
      fieldStartInset: AttachCaptionBar.fieldStartInset,
      spec: ComposerSpec(
        messageLengthLimit: _send.captionLimit,
        messageLengthCounterFrom: switch (from) {
          final from? => math.max(0, from),
          null => null,
        },
        actions: [
          // The caption's panel toggle, as the chat's: the emoji page in the
          // keyboard's place, or back.
          if (addMore != null)
            ActionDescriptor(
              id: 'attach-caption-add-photo',
              icon: ChromeIconId.addPhoto,
              semanticLabel: strings.captionAddPhoto,
              placement: ActionPlacement.leading,
              visible: addPhotoShown,
              onTap: () => _addMore(dock),
              wrap: _fadeIn,
            ),
          if (dock != null)
            ActionDescriptor(
              id: 'attach-caption-panel',
              icon: panelUp ? ChromeIconId.keyboard : ChromeIconId.emoji,
              semanticLabel: panelUp
                  ? composerStrings.showKeyboardAction
                  : composerStrings.showPanelAction,
              placement: ActionPlacement.leading,
              visible: !addPhotoShown,
              onTap: dock.togglePanel,
              wrap: addMore == null ? null : _fadeIn,
            ),
        ],
      ),
    );
  }

  // A leading button that takes the place fades in.
  static Widget _fadeIn(BuildContext context, Widget button) =>
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: AttachCaptionBar.addMoreFade,
        builder: (context, t, child) => Opacity(opacity: t, child: child),
        child: button,
      );

  @override
  Widget build(BuildContext context) => switch (widget.dock) {
    // The dock's pad goes under the island and under Send alike, so Send
    // stays on the island's baseline with the keyboard down, up, or the
    // panel in its place.
    final dock? => ListenableBuilder(
      listenable: dock.changes,
      builder: (context, _) => ValueListenableBuilder<double>(
        valueListenable: dock.fieldBottomPad,
        builder: (context, pad, _) => _bar(context, dock: dock, bottomPad: pad),
      ),
    ),
    null => _bar(context, dock: null, bottomPad: 0),
  };

  Widget _bar(
    BuildContext context, {
    required AttachCaptionDock? dock,
    required double bottomPad,
  }) => Material(
    type: MaterialType.transparency,
    // The chat's own composer island: the field in its floating pill, with
    // the island's margins and glass, and Send beside it.
    child: Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: AnimatedBuilder(
              animation: _$shake,
              builder: (context, field) => Transform.translate(
                key: const ValueKey('attach-caption-shake'),
                offset: Offset(
                  6 *
                      math.sin(_$shake.value * 6 * math.pi) *
                      (1 - _$shake.value),
                  0,
                ),
                child: field,
              ),
              child: _composer(context, dock: dock, bottomPad: bottomPad),
            ),
          ),
          // On the island's baseline: the composer's bottom margin and the
          // dock's pad under it.
          Padding(
            padding: EdgeInsets.only(
              bottom: ComposerMetrics.islandBottomGap + bottomPad,
            ),
            child: switch (widget.reveal) {
              final reveal? => AnimatedBuilder(
                animation: reveal,
                child: AttachSendButton(
                  controller: _send,
                  beforeSend: widget.beforeSend,
                  showsCount: widget.showsCount,
                ),
                builder: (context, button) {
                  final from = _send.policy.panel.sendButtonFromScale;
                  return Transform.scale(
                    key: const ValueKey('attach-send-reveal'),
                    scale: from + (1 - from) * reveal.value,
                    child: button,
                  );
                },
              ),
              null => AttachSendButton(
                controller: _send,
                beforeSend: widget.beforeSend,
                showsCount: widget.showsCount,
              ),
            },
          ),
        ],
      ),
    ),
  );
}

/// The send button with the selection's count, bouncing when it changes. A
/// tap sends; a long press opens the send menu.
class AttachSendButton extends StatefulWidget {
  /// The send button of [controller].
  const AttachSendButton({
    required this.controller,
    this.beforeSend,
    this.showsCount = true,
    super.key,
  });

  /// The panel's state.
  final AttachSendController controller;

  /// Whether it carries the selection's count.
  final bool showsCount;

  /// Runs before a tap sends.
  final VoidCallback? beforeSend;

  @override
  State<AttachSendButton> createState() => _AttachSendButtonState();
}

class _AttachSendButtonState extends State<AttachSendButton>
    with TickerProviderStateMixin {
  late final AnimationController _$bounce;
  late final AnimationController _$roll;
  late int _count = widget.controller.selection.length;
  // The count rolling from [_from] to [_count]; 0 is no text.
  late int _from = _count;

  @override
  void initState() {
    super.initState();
    _$bounce = AnimationController.unbounded(vsync: this, value: 1);
    _$roll = AnimationController(vsync: this, value: 1);
    widget.controller.selection.changes.addListener(_counted);
  }

  @override
  void dispose() {
    widget.controller.selection.changes.removeListener(_counted);
    _$bounce.dispose();
    _$roll.dispose();
    super.dispose();
  }

  Future<void> _counted() async {
    final count = widget.controller.selection.length;
    if (count == _count) return;
    final grew = count > _count;
    final speed = ChromeMotionScope.of(context).speed;
    setState(() {
      // A roll in flight starts again from the value it shows most.
      _from = _$roll.value < 0.5 ? _from : _count;
      _count = count;
    });
    _$roll.value = 0;
    unawaited(
      _$roll
          .animateTo(
            1,
            duration: speed.scale(AttachCountBadge.roll),
            curve: Curves.easeOutQuint,
          )
          .orCancel
          .then((_) {}, onError: (Object _) {}),
    );
    if (count == 0) return;
    final bounce = widget.controller.policy.panel.countBounce;
    if (speed.isInstant) return;
    final peak = grew ? bounce.up : bounce.down;
    try {
      if (bounce.out case final out?) {
        final spec = out.withSpeed(speed);
        await _$bounce
            .animateTo(peak, duration: spec.duration, curve: spec.curve)
            .orCancel;
      } else {
        _$bounce.value = peak;
      }
      // Unbounded, so an overshooting back curve passes 1 and returns.
      final back = bounce.back.withSpeed(speed);
      await _$bounce
          .animateTo(1, duration: back.duration, curve: back.curve)
          .orCancel;
      _$bounce.value = 1;
    } on TickerCanceled {
      return;
    }
  }

  void _openMenu() {
    final send = widget.controller;
    final items = send.sendMenu;
    if (items.isEmpty) return;
    final strings = ChromeStringsScope.attachOf(context);
    final box = context.findRenderObject()! as RenderBox;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    unawaited(
      AttachMenu.show(
        context,
        anchor: anchor,
        look: AttachMenu.sendLook,
        entries: [
          for (final item in items)
            AttachMenuEntry(
              id: 'send-${item.name}',
              label: switch (item) {
                AttachSendMenuItem.silent => strings.sendSilently,
                AttachSendMenuItem.schedule => strings.schedule,
                AttachSendMenuItem.whenOnline => strings.sendWhenOnline,
                AttachSendMenuItem.captionAbove =>
                  send.options.value.captionAbove
                      ? strings.captionBelow
                      : strings.captionAbove,
                AttachSendMenuItem.highQuality =>
                  send.options.value.highQuality
                      ? strings.standardQuality
                      : strings.highQuality,
                AttachSendMenuItem.spoiler =>
                  send.allSpoilered
                      ? strings.disableSpoiler
                      : strings.enableSpoiler,
              },
              onSelected: (context) => send.runSendMenu(item, context),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final strings = ChromeStringsScope.attachOf(context);
    final size = widget.controller.policy.panel.sendButtonSize;
    return Semantics(
      button: true,
      label: strings.sendAction,
      // The long press and the secondary click open the send menu; the
      // press itself shows the chrome's ink and sends on a tap.
      child: GestureDetector(
        onLongPress: _openMenu,
        onSecondaryTap: _openMenu,
        child: ChromeInk(
          key: const ValueKey('attach-send'),
          color: ChromeButtonInks.pressOnAccentOf(palette),
          hoverColor: ChromeButtonInks.hoverOnAccentOf(palette),
          circleRadius: size / 2,
          onTap: () {
            widget.beforeSend?.call();
            widget.controller.send();
          },
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.accent,
                      shape: BoxShape.circle,
                    ),
                    child: ChromeIcon(
                      ChromeIconId.send,
                      color: palette.onAccent,
                      size: size * 0.5,
                    ),
                  ),
                ),
                // The count sits on the button's top-start corner, its top on
                // the button's top, its centre on the button's start edge. It
                // stays while it rolls away to nothing.
                PositionedDirectional(
                  start: 0,
                  top: 0,
                  child: FractionalTranslation(
                    translation: Offset(
                      Directionality.of(context) == TextDirection.rtl
                          ? 0.5
                          : -0.5,
                      0,
                    ),
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_$bounce, _$roll]),
                      builder: (context, _) {
                        // Eased by its own animation (ease out quint).
                        final t = _$roll.value;
                        final old = _from == 0 ? '' : '$_from';
                        final text = _count == 0 ? '' : '$_count';
                        // Shown while either end has text, scaled by it.
                        final shown =
                            (old.isEmpty ? 0.0 : 1 - t) +
                            (text.isEmpty ? 0.0 : t);
                        if (shown <= 0 || !widget.showsCount) {
                          return const SizedBox.shrink();
                        }
                        final badge = AttachCountBadge(
                          from: old,
                          to: text,
                          t: t,
                        );
                        return Transform.scale(
                          key: const ValueKey('attach-send-bounce'),
                          scale: _$bounce.value * shown,
                          // Where the policy opens the preview from the
                          // count, a tap on it opens the selected-items
                          // preview (and closes it), not a send.
                          child:
                              widget.controller.policy.selectionHeader
                                      .opensFrom(
                                        AttachPreviewEntry.sendCount,
                                      ) &&
                                  widget.controller.header.previewHosted
                              ? ChromeInk(
                                  key: const ValueKey('attach-send-count-tap'),
                                  color: ChromeButtonInks.pressOnAccentOf(
                                    palette,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AttachCountBadge.diameter,
                                  ),
                                  onTap: widget.controller.header.togglePreview,
                                  child: badge,
                                )
                              : badge,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The send button's count: the button's fill with a ring of the sheet's
/// background around it, so it reads as cut out of what it overlaps, and
/// the count in white bold 12.
///
/// The count rolls from [from] to [to] at [t] (0 to 1) as the reference's
/// animated text does: aligned from the end, a digit that stays slides to
/// its new place, a digit that goes drops [moveAmplitude] of the text size
/// and fades, a digit that comes drops in from that far above and fades in;
/// the badge's width follows the text's, at least [diameter].
class AttachCountBadge extends StatelessWidget {
  /// The badge of [to], rolling from [from] at [t].
  const AttachCountBadge({
    required this.to,
    this.from = '',
    this.t = 1,
    super.key,
  });

  /// The count shown, '' for none.
  final String to;

  /// The count it rolls from, '' for none.
  final String from;

  /// How far the roll is, 0 to 1 (already eased).
  final double t;

  /// The badge's least size (`max(9 + textWidth, 18)`).
  static const double diameter = 18;

  /// What the count's width is padded by.
  static const double padding = 9;

  /// The ring in the sheet's background around the fill.
  static const double ring = 2;

  /// The text size of the count.
  static const double fontSize = 12;

  /// How far a digit moves as it comes or goes, in text sizes.
  static const double moveAmplitude = 0.3;

  /// How long the count takes to roll to a new value (ease out quint).
  static const Duration roll = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final tokens = ChromeThemeScope.attachOf(context);
    final style = ChromeTypography.of(context).copyWith(
      color: palette.onAccent,
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1,
    );
    final direction = Directionality.of(context);
    double widthOf(String text) => text.isEmpty
        ? 0
        : (TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: direction,
          )..layout()).width;
    final oldWidth = widthOf(from);
    final newWidth = widthOf(to);
    final width = oldWidth + (newWidth - oldWidth) * t;
    final inner = math.max(padding + width, diameter);
    const move = fontSize * moveAmplitude;

    // Digits from the end: the i-th from the end of each.
    final children = <Widget>[];
    final count = math.max(from.length, to.length);
    for (var i = 0; i < count; i++) {
      final o = i < from.length ? from[from.length - 1 - i] : null;
      final n = i < to.length ? to[to.length - 1 - i] : null;
      // Where the digit's end sits from the text's end, in each.
      final oldEnd = widthOf(from.substring(math.max(0, from.length - i)));
      final newEnd = widthOf(to.substring(math.max(0, to.length - i)));
      Widget digit(
        String c, {
        required double end,
        required double dy,
        required double opacity,
      }) => Positioned(
        right: end,
        top: dy,
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Text(c, style: style),
        ),
      );
      if (o != null && o == n) {
        children.add(
          digit(o, end: oldEnd + (newEnd - oldEnd) * t, dy: 0, opacity: 1),
        );
        continue;
      }
      if (o != null && t < 1) {
        children.add(digit(o, end: oldEnd, dy: move * t, opacity: 1 - t));
      }
      if (n != null) {
        children.add(digit(n, end: newEnd, dy: -move * (1 - t), opacity: t));
      }
    }
    return Container(
      key: const ValueKey('attach-send-count'),
      width: inner + 2 * ring,
      height: diameter + 2 * ring,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.accent,
        borderRadius: BorderRadius.circular(diameter / 2 + ring),
        border: Border.all(color: tokens.background, width: ring),
      ),
      child: ClipRect(
        child: SizedBox(
          width: width,
          height: fontSize,
          child: Stack(clipBehavior: Clip.none, children: children),
        ),
      ),
    );
  }
}

/// The overflow button for a page's header: the policy's overflow entries
/// that show for the selection.
class AttachOverflowButton extends StatelessWidget {
  /// The overflow button of [controller].
  const AttachOverflowButton({required this.controller, super.key});

  /// The panel's state.
  final AttachSendController controller;

  // Without an entry there is no button: its menu would open with nothing in
  // it.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      ListenableBridge(controller.selection.changes),
      controller.options,
      controller.caption.text,
    ]),
    builder: (context, _) => controller.overflow.isEmpty
        ? const SizedBox.shrink()
        : _button(context),
  );

  Widget _button(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    final palette = ChromeThemeScope.paletteOf(context);
    return Semantics(
      button: true,
      label: strings.moreOptions,
      child: ChromeInk(
        key: const ValueKey('attach-overflow'),
        color: ChromeButtonInks.pressOf(palette),
        hoverColor: ChromeButtonInks.hoverOf(palette),
        circleRadius: 20,
        onTap: () {
          final box = context.findRenderObject()! as RenderBox;
          final anchor = box.localToGlobal(Offset.zero) & box.size;
          final send = controller;
          final many = send.selection.length > 1;
          final high = send.options.value.highQuality;
          unawaited(
            AttachMenu.show(
              context,
              anchor: anchor,
              entries: [
                for (final item in send.overflow)
                  AttachMenuEntry(
                    id: 'overflow-${item.name}',
                    label: switch (item) {
                      AttachOverflowItem.openExternal => strings.openExternal,
                      AttachOverflowItem.sendAsFiles =>
                        many ? strings.sendAsFiles : strings.sendAsFile,
                      AttachOverflowItem.withoutGrouping =>
                        strings.sendWithoutGrouping,
                      AttachOverflowItem.spoiler =>
                        send.allSpoilered
                            ? strings.disableSpoiler
                            : strings.enableSpoiler,
                      AttachOverflowItem.quality =>
                        high ? strings.standardQuality : strings.highQuality,
                      AttachOverflowItem.highQuality => strings.sendInHd,
                      AttachOverflowItem.captionAbove =>
                        send.options.value.captionAbove
                            ? strings.captionBelow
                            : strings.captionAbove,
                    },
                    onSelected: (_) async => send.runOverflow(item),
                  ),
              ],
            ),
          );
        },
        child: SizedBox(
          width: 44,
          height: 44,
          child: ChromeIcon(ChromeIconId.more, color: palette.iconIdle),
        ),
      ),
    );
  }
}

/// One entry of an [AttachMenu].
@immutable
final class AttachMenuEntry {
  /// An entry labelled [label].
  const AttachMenuEntry({
    required this.id,
    required this.label,
    required this.onSelected,
  });

  /// Its name; its row's key is `ChromeMenuRow.keyOf('attach-menu-<id>')`.
  final String id;

  /// Its label.
  final String label;

  /// Runs when it is chosen, as the menu starts to close, with the context
  /// the menu was opened from.
  final Future<void> Function(BuildContext context) onSelected;
}

/// The sheet's small menus (the send menu, the overflow menu, the confirm
/// box's menus): the classic chrome menu, placed against the control that
/// opened it.
abstract final class AttachMenu {
  /// The send button's held menu: the context popup standing above the
  /// button, over a light dim.
  static const ChromeMenuLook sendLook = ChromeMenuLook.classic(
    placement: ClassicMenuLook.popUp,
    motion: AppearMotion.zoom(),
    dim: 0.2,
  );

  /// An overflow button's menu: the popup dropped over the button from its
  /// end corner.
  static const ChromeMenuLook overflowLook = ChromeMenuLook.classic();

  /// Shows [entries] against [anchor] (global) in [look] and runs the chosen
  /// one with [context] as its menu starts to close; completes once the
  /// menu has gone.
  ///
  /// A raised keyboard (the caption's) goes down as it opens and stays down
  /// when it closes ([SurfaceKeyboard.closeForOpen]).
  ///
  /// [byHold] when a held press opened it: it plays the platform's
  /// long-press feedback, and the press takes no further part.
  static Future<void> show(
    BuildContext context, {
    required Rect anchor,
    required List<AttachMenuEntry> entries,
    ChromeMenuLook look = overflowLook,
    bool byHold = false,
  }) {
    SurfaceKeyboard.closeForOpen();
    final handle = ChromeMenu.show(
      context,
      anchor: anchor,
      look: look,
      byHold: byHold,
      entries: [
        for (final entry in entries)
          ChromeMenuEntry.action(
            id: 'attach-menu-${entry.id}',
            label: entry.label,
            onSelected: () {
              if (context.mounted) unawaited(entry.onSelected(context));
            },
          ),
      ],
    );
    if (byHold) handle.cancel();
    return handle.closed;
  }

  /// The album switcher's list: the classic popup dropped down from the
  /// switcher, lined up with its start.
  static const ChromeMenuLook albumLook = ChromeMenuLook.classic(
    placement: ChromeMenuPlacement(covers: true, align: ChromeMenuAlign.start),
    // A row of the album list: the 30 square cover 16 in from the start,
    // the name 12 after it, then the count.
    style: ChromeMenuStyle(rowInset: 16, iconSize: 30, labelInset: 42),
  );

  /// Shows the albums of [menu] at the switcher (the library picker's
  /// `albumMenu` seam): each row the album's cover, its name and its count,
  /// in the library's order. A tap on a row, or a press slid down out of the
  /// switcher and lifted on one, switches to it.
  static PresentedMenu presentAlbums(
    BuildContext context,
    LibraryAlbumMenu menu,
  ) {
    SurfaceKeyboard.closeForOpen();
    final placeholder = ChromeThemeScope.paletteOf(context).surfaceSelected;
    return _AlbumMenu(
      ChromeMenu.show(
        context,
        anchor: menu.anchor,
        look: albumLook,
        byHold: menu.held,
        entries: [
          for (final album in menu.albums)
            ChromeMenuEntry.action(
              id: 'attach-album-${album.id.value}',
              label: menu.labels.titleOf(album),
              detail: '${album.count}',
              icon: LibraryAlbumCover(
                album: album,
                extent: 30,
                placeholder: placeholder,
              ),
              onSelected: () => menu.onSelected(album),
            ),
        ],
      ),
    );
  }
}

// A chrome menu as the library picker's seam sees it.
final class _AlbumMenu implements PresentedMenu {
  const _AlbumMenu(this.handle);

  final ChromeMenuHandle handle;

  @override
  Future<void> get closed => handle.closed;

  @override
  void close() => handle.close();

  @override
  void track(Offset global) => handle.track(global);

  @override
  void release() => handle.release();

  @override
  void cancel() => handle.cancel();
}

/// The panel taking the tab bar's place while something is selected: it
/// comes in by the policy's reveal (Android: a fade and the send button
/// growing from 0.2; iOS: a rise of 44 and a fade) and leaves the same way
/// when the selection empties.
class AttachPanelReveal extends StatefulWidget {
  /// The reveal of [controller]'s panel.
  const AttachPanelReveal({required this.controller, this.slot, super.key});

  /// The panel's state.
  final AttachSendController controller;

  /// What stands above the panel's place (a page's bottom slot), its value
  /// null for nothing: on the keyboard or the safe area while the panel is
  /// away, rising with the panel as it comes in under it.
  final ValueListenable<Widget?>? slot;

  @override
  State<AttachPanelReveal> createState() => _AttachPanelRevealState();
}

class _AttachPanelRevealState extends State<AttachPanelReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$shown = AnimationController(
    vsync: this,
    value: widget.controller.selection.isEmpty ? 0 : 1,
  );
  Curve _curve = Curves.linear;

  @override
  void initState() {
    super.initState();
    widget.controller.selection.changes.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.selection.changes.removeListener(_changed);
    _$shown.dispose();
    super.dispose();
  }

  void _changed() {
    final show = widget.controller.selection.isNotEmpty;
    final spec = widget.controller.policy.panel.reveal.withSpeed(
      ChromeMotionScope.of(context).speed,
    );
    _curve = spec.curve;
    unawaited(_$shown.animateTo(show ? 1 : 0, duration: spec.duration));
  }

  @override
  Widget build(BuildContext context) {
    final rise = widget.controller.policy.panel.revealRise;
    final curved = CurvedAnimation(parent: _$shown, curve: _curve);
    final slot = widget.slot;
    return AnimatedBuilder(
      animation: Listenable.merge([_$shown, slot]),
      // The composer's island floats over the page as it does over the
      // chat; the sheet's bottom fade is under it, not a band.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AttachCaptionBar(
            controller: widget.controller,
            reveal: curved,
            dock: widget.controller.captionDock,
          ),
          // Under the caption: the dock's place (the keyboard's or the
          // panel's, the safe area in it); with no dock, the safe area, which
          // a raised keyboard covers (the sheet lifts the bar by its inset).
          switch (widget.controller.captionDock) {
            final dock? => dock.buildPlace(context),
            null => SizedBox(
              height: MediaQuery.viewInsetsOf(context).bottom > 0
                  ? 0
                  : MediaQuery.paddingOf(context).bottom,
            ),
          },
        ],
      ),
      builder: (context, panel) {
        final t = _curve.transform(_$shown.value);
        final share = t.clamp(0.0, 1.0);
        final above = slot?.value;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (above != null) ...[
              KeyedSubtree(key: const ValueKey('attach-slot'), child: above),
              SizedBox(height: _slotRest(context) * (1 - share)),
            ],
            // Under a slot the panel's place grows with its reveal, so the
            // slot rises from where it stood instead of jumping over it.
            Align(
              key: const ValueKey('attach-panel-place'),
              alignment: Alignment.bottomCenter,
              heightFactor: above == null ? 1 : share,
              child: Offstage(
                offstage: _$shown.value == 0,
                child: IgnorePointer(
                  ignoring: _$shown.value < 1,
                  child: Opacity(
                    key: const ValueKey('attach-panel'),
                    opacity: share,
                    child: Transform.translate(
                      offset: Offset(0, rise * (1 - t)),
                      child: panel,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // How far the slot stands above the bar's bottom while the panel is away:
  // the safe area a keyboard does not cover, and the keyboard itself where
  // the bar stands under it (over a dock) instead of on it.
  double _slotRest(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom +
      switch (widget.controller.captionDock) {
        null => 0,
        _ => MediaQuery.viewInsetsOf(context).bottom,
      };
}
