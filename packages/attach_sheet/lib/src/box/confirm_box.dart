import 'dart:async';
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controller.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_previews.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:attach_sheet/src/drop/attach_drop_overlay.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/panel/attach_spoiler_clock.dart';
import 'package:attach_sheet/src/policy/attach_panel_style.dart';
import 'package:attach_sheet/src/policy/confirm_box_shortcut.dart';
import 'package:attach_sheet/src/policy/confirm_box_style.dart';
import 'package:attach_sheet/src/policy/drop_zone_policy.dart';
import 'package:attach_sheet/src/sheet/attach_outcome.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mpx_core/mpx_core.dart' show PlaybackClock;
import 'package:mpx_editor/mpx_editor.dart' show EditShortcut;

/// The **confirm box**: the desktop and web modal every intake route leads
/// to, with the family's previews, options, reorder, per-item actions,
/// caption, send menu and keys.
abstract final class ConfirmBox {
  /// Shows the box of [controller] and completes with its outcome: a send,
  /// or a cancel with the caption to give back to the composer.
  ///
  /// A raised keyboard goes down as it opens, and nothing gives it back
  /// when it closes ([SurfaceKeyboard.closeForOpen]): the host refocuses
  /// its field on purpose if it wants typing to go on.
  ///
  /// The outcome comes as the box starts to leave, and the box draws
  /// [controller] until it is off the screen: dispose it in [onGone].
  ///
  /// Where the controller reads facts the box comes in once they are read, at
  /// most `ConfirmBoxStyle.wait` later.
  ///
  /// Nothing opens over an empty selection (each file was refused): it is
  /// cancelled at once, as when the last item is removed from the box.
  static Future<AttachOutcome> show(
    BuildContext context, {
    required ConfirmBoxController controller,
    ConfirmBoxSlots slots = const ConfirmBoxSlots(),
    VoidCallback? onGone,
  }) async {
    if (controller.selection.isEmpty) {
      onGone?.call();
      return AttachOutcome.cancelled(controller.panel.caption.richText);
    }
    final style = controller.style;
    SurfaceKeyboard.closeForOpen();
    if (controller.isReadingFacts) {
      controller.isOpening = true;
      await controller.factsRead.timeout(style.wait, onTimeout: () {});
      controller.isOpening = false;
      if (!context.mounted) {
        onGone?.call();
        return AttachOutcome.cancelled(controller.panel.caption.richText);
      }
    }
    final speed = ChromeMotionScope.of(context).speed;
    // A layer: what the host raises while the box is up shows over it, and a box
    // of the host's own may take its place.
    final layer = ChromeBoxLayer(
      barrierCurve: style.dimCurve,
      barrierDismissible: style.dismissesOnOutsideTap,
      barrierColor: Color.fromRGBO(0, 0, 0, style.dimOpacity),
      transitionDuration: speed.scale(style.open.duration),
      reverseTransitionDuration: speed.scale(style.close.duration),
      transition: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: style.open.curve,
          reverseCurve: style.close.curve,
        );
        final rise = speed.isInstant ? 0.0 : style.rise;
        return FadeTransition(
          opacity: curved,
          child: AnimatedBuilder(
            animation: curved,
            child: child,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, rise * (1 - curved.value)),
              child: child,
            ),
          ),
        );
      },
      builder: (context) => ChromeTextRoot(
        child: ConfirmBoxView(controller: controller, slots: slots),
      ),
    );
    if (onGone != null) {
      // The route completes in the frame that takes its page off the tree: the
      // page lets go of the controller at that frame's end.
      layer.completed
          .whenComplete(
            () => WidgetsBinding.instance
              ..addPostFrameCallback((_) => onGone())
              ..ensureVisualUpdate(),
          )
          .ignore();
    }
    final outcome = await Navigator.of(context).push(layer);
    return switch (outcome) {
      final AttachOutcome outcome => outcome,
      _ => AttachOutcome.cancelled(controller.panel.caption.richText),
    };
  }
}

/// The box itself, for [ConfirmBox.show] (and tests).
class ConfirmBoxView extends StatefulWidget {
  /// The box of [controller].
  const ConfirmBoxView({
    required this.controller,
    this.slots = const ConfirmBoxSlots(),
    super.key,
  });

  /// The box's state.
  final ConfirmBoxController controller;

  /// The host's parts.
  final ConfirmBoxSlots slots;

  @override
  State<ConfirmBoxView> createState() => _ConfirmBoxViewState();
}

class _ConfirmBoxViewState extends State<ConfirmBoxView> {
  final FocusNode _$keys = FocusNode(debugLabel: 'ConfirmBox');
  final GlobalKey _$scope = GlobalKey();
  final PlaybackClock _$clock = PlaybackClock();

  ConfirmBoxController get _box => widget.controller;
  ConfirmBoxStyle get _style => _box.style;

  @override
  void initState() {
    super.initState();
    _box.onOutcome = _close;
    _box.selection.changes.addListener(_selectionChanged);
    _box.panel.options.addListener(_rebuild);
    _box.remember.addListener(_rebuild);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _box.panel.caption.focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _box.onOutcome = null;
    _box.selection.changes.removeListener(_selectionChanged);
    _box.panel.options.removeListener(_rebuild);
    _box.remember.removeListener(_rebuild);
    _$keys.dispose();
    _$clock.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _selectionChanged() {
    if (!mounted) return;
    // Deleting the last item closes the box and returns the caption.
    if (_box.selection.isEmpty) {
      _box.cancel();
      return;
    }
    setState(() {});
  }

  void _close(AttachOutcome outcome) => ChromeBoxLayer.maybeOf(context) == null
      ? Navigator.of(context).pop(outcome)
      : ChromeBoxLayer.closeBox(context, outcome);

  bool get _composing {
    final value = _box.panel.caption.text.value;
    return value.composing.isValid && !value.composing.isCollapsed;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    final asked = ConfirmBoxShortcut.of(
      event,
      held: keys.logicalKeysPressed,
      isApple: EditShortcut.isOnApple,
      shortcuts: _style.shortcuts,
    );
    // The first of them that the box offers now.
    if (asked.any(_does)) return KeyEventResult.handled;
    if (event case KeyDownEvent(:final character?)
        when _style.printableKeyFocusesCaption &&
            !_box.panel.caption.focusNode.hasFocus &&
            character.trim().isNotEmpty &&
            !keys.isControlPressed &&
            !keys.isMetaPressed) {
      _box.panel.caption.focusNode.requestFocus();
    }
    return KeyEventResult.ignored;
  }

  // Whether the box offers [shortcut], done if so.
  bool _does(ConfirmBoxShortcut shortcut) {
    final isEdit = _box.editStyle != null;
    switch (shortcut) {
      case ConfirmBoxShortcut.cancel:
        if (!(_box.popup?.close() ?? false)) _box.cancel();
        return true;
      case ConfirmBoxShortcut.submit:
        if (_composing) return false;
        _box.submit.run();
        return true;
      case ConfirmBoxShortcut.add:
        if (isEdit) return false;
        unawaited(_box.pickAndAdd());
        return true;
      case ConfirmBoxShortcut.itemMenu:
        if (!isEdit) return false;
        _box.itemMenu?.call();
        return true;
      case ConfirmBoxShortcut.editItem:
        final item = _box.selection.items.firstOrNull;
        if (!isEdit || item == null || !_box.canEdit(item)) return false;
        unawaited(_edit(item));
        return true;
    }
  }

  // The parts are under the box's scope, which this state's context is not.
  Future<void> _edit(AttachItem item) => switch (_$scope.currentContext) {
    final context? => ConfirmBoxScope.over(
      context,
      () => _box.edit(context, item),
    ),
    null => Future.value(),
  };

  String _title(AttachStrings strings) {
    final items = _box.selection.items;
    final n = items.length;
    final asFiles = _box.panel.options.value.asFiles;
    final allPhotos =
        !asFiles && items.every((i) => i.effectiveKind == AttachKind.photo);
    final allVideos =
        !asFiles && items.every((i) => i.effectiveKind == AttachKind.video);
    if (_box.isReplacing && n == 1) {
      return switch (asFiles ? AttachKind.file : items.single.effectiveKind) {
        AttachKind.photo => strings.replacePhoto,
        AttachKind.video => strings.replaceVideo,
        AttachKind.animation => strings.replaceGif,
        AttachKind.audio || AttachKind.file => strings.replaceFile,
      };
    }
    switch (_style.titles) {
      case ConfirmBoxTitles.selected:
        if (n == 1) {
          return switch (asFiles
              ? AttachKind.file
              : items.single.effectiveKind) {
            AttachKind.photo => strings.sendPhoto,
            AttachKind.video || AttachKind.animation => strings.sendVideo,
            AttachKind.audio || AttachKind.file => strings.sendFile,
          };
        }
        return allPhotos ? strings.photosSelected(n) : strings.filesSelected(n);
      case ConfirmBoxTitles.sendCount:
        if (n == 1 &&
            !asFiles &&
            items.single.effectiveKind == AttachKind.animation) {
          return strings.sendGif;
        }
        if (n == 1) {
          return allPhotos
              ? strings.sendPhoto
              : allVideos
              ? strings.sendVideo
              : strings.sendFile;
        }
        if (allPhotos) return strings.sendPhotos(n);
        if (allVideos) return strings.sendVideos(n);
        return strings.sendFiles(n);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = _style.colors(
      ChromeThemeScope.paletteOf(context),
      ChromeThemeScope.attachOf(context),
    );
    final size = MediaQuery.sizeOf(context);
    final width = math.min(_style.width, size.width - 2 * _style.windowSide);
    final maxHeight = math.min(
      _style.maxHeight ?? double.infinity,
      size.height - 2 * _style.windowInset,
    );
    Widget box = Container(
      key: const ValueKey('confirm-box'),
      width: width,
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(_style.radius),
      ),
      clipBehavior: Clip.antiAlias,
      child: _content(context, colors, width: width),
    );
    if (_box.dropSource case final source?) {
      box = ValueListenableBuilder<double?>(
        valueListenable: _box.preparing,
        child: box,
        builder: (context, share, child) => AttachDropOverlay(
          source: source,
          policy: _box.policy,
          zones: share == null
              ? _box.policy.boxDropZones(
                  sendsMedia: !_box.panel.options.value.asFiles,
                )
              : const DropZonePolicy.none(),
          maxFileBytes: _box.selection.limits.fileSizeLimit,
          onDrop: (files, _) => _box.addFiles(files),
          onRefused: _box.onDropRefused,
          child: child ?? const SizedBox.shrink(),
        ),
      );
    }
    Widget page = Focus(
      focusNode: _$keys,
      onKeyEvent: _key,
      child: Center(
        // The box's text is the chrome face over whatever theme the route
        // finds; the Material is for the inks.
        child: Material(
          type: MaterialType.transparency,
          child: ChromeSheetRoot(
            avoidsKeyboard: false,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_style.radius),
                boxShadow: [
                  BoxShadow(
                    color: colors.shadow,
                    blurRadius: _style.shadowBlur,
                    offset: _style.shadowOffset,
                  ),
                ],
              ),
              child: box,
            ),
          ),
        ),
      ),
    );
    // A click anywhere in the window leaves the caption the keys.
    if (_style.footer == ConfirmBoxFooter.line) {
      page = TapRegion(
        groupId: EditableText,
        behavior: HitTestBehavior.translucent,
        child: page,
      );
    }
    return ConfirmBoxScope(
      box: _box,
      colors: colors,
      clock: AttachSpoilerClock(_$clock),
      child: _box.popup?.wrapPage(context, page) ?? page,
    );
  }

  Widget _content(
    BuildContext context,
    ConfirmBoxColors colors, {
    required double width,
  }) {
    final sides = (_style.width - _style.previewWidth) / 2;
    final previews = math.max(0, width - 2 * sides).toDouble();
    final hasChecks = _style.options == ConfirmBoxOptions.checkboxes;
    final isLine = _style.footer == ConfirmBoxFooter.line;
    return Stack(
      key: _$scope,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_box.editStyle case final edit?)
              SizedBox(height: edit.top)
            else
              _header(context, colors),
            ?widget.slots.header?.call(context),
            Flexible(
              child: ConfirmBoxList(
                padding: EdgeInsets.symmetric(horizontal: sides),
                child: ConfirmBoxPreviews(width: previews, slots: widget.slots),
              ),
            ),
            if ((_box.editHint, _style.hint) case (
              final hint?,
              final style?,
            ) when _box.selection.items.any(_isPhotoToEdit))
              ValueListenableBuilder<bool>(
                valueListenable: hint.isShown,
                builder: (context, isShown, _) => isShown
                    ? Padding(
                        padding: EdgeInsets.only(
                          left: sides,
                          right: sides,
                          top: style.top,
                        ),
                        child: Text(
                          ChromeStringsScope.attachOf(context).box.editHint,
                          key: const ValueKey('confirm-box-hint'),
                          style: ChromeTypography.of(
                            context,
                          ).copyWith(color: colors.muted).merge(style.text),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            if (hasChecks)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: sides),
                child: const ConfirmBoxChecks(),
              ),
            if (isLine) ...[
              Padding(
                padding: EdgeInsets.only(
                  left: sides,
                  right: sides,
                  top: _style.field.skip,
                ),
                child: const ConfirmBoxField(),
              ),
              if (_box.editStyle != null)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: sides),
                  child: const ConfirmBoxError(),
                ),
              ConfirmBoxButtons(onCancel: _box.cancel),
            ] else ...[
              _progress(colors),
              AttachCaptionBar(controller: _box.panel),
            ],
          ],
        ),
        // Under Send.
        if (isLine)
          Positioned(left: 0, right: 0, bottom: 0, child: _progress(colors)),
      ],
    );
  }

  bool _isPhotoToEdit(AttachItem item) =>
      item.effectiveKind == AttachKind.photo && _box.canEdit(item);

  Widget _progress(ConfirmBoxColors colors) => ValueListenableBuilder<double?>(
    valueListenable: _box.preparing,
    builder: (context, share, _) => share == null
        ? const SizedBox.shrink()
        : LinearProgressIndicator(
            key: const ValueKey('confirm-box-preparing'),
            value: share,
            minHeight: _style.progress,
            color: colors.accent,
            backgroundColor: colors.strip,
          ),
  );

  Widget _header(BuildContext context, ConfirmBoxColors colors) {
    final strings = ChromeStringsScope.attachOf(context);
    final style = _style.header;
    final hasButton = switch (_style.options) {
      ConfirmBoxOptions.moreMenu => true,
      ConfirmBoxOptions.checkboxes => _box.panel.sendMenu.isNotEmpty,
    };
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: style.height),
      child: Stack(
        children: [
          Padding(
            padding: style.padding,
            child: Text(
              _title(strings),
              key: const ValueKey('confirm-box-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ChromeTypography.of(
                context,
              ).copyWith(color: colors.title).merge(style.title),
            ),
          ),
          if (hasButton)
            PositionedDirectional(
              top: 0,
              end: 0,
              child: Builder(
                builder: (context) => Semantics(
                  button: true,
                  label: strings.moreOptions,
                  child: ChromeInk(
                    key: const ValueKey('confirm-box-more'),
                    color: colors.press,
                    circleRadius: style.buttonInk,
                    onTap: () => _openMenu(context, strings),
                    child: SizedBox.fromSize(
                      size: style.button,
                      child: Center(
                        child: ChromeIcon(
                          ChromeIconId.more,
                          size: style.iconSize,
                          color: colors.icon,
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

  // The options of the send: the desktop's send menu, or the web's own.
  void _openMenu(BuildContext button, AttachStrings strings) {
    if (_style.options == ConfirmBoxOptions.moreMenu)
      return _openMore(button, strings);
    unawaited(
      ConfirmBoxScope.menu(
        button,
        anchor: button.globalRect,
        entries: AttachMenu.sendEntries(button, _box.panel),
      ),
    );
  }

  void _openMore(BuildContext button, AttachStrings strings) {
    final box = _box;
    final options = box.panel.options.value;
    final shown = box.visibility;
    final hasMedia = box.selection.items.any((i) => i.kind.isMedia);
    final many = box.selection.length > 1;
    final groupable =
        box.selection.length > 1 &&
        box.selection.limits.groupingAllowed &&
        !box.selection.items.any(
          (i) => i.effectiveKind == AttachKind.animation,
        );
    unawaited(
      AttachMenu.show(
        context,
        anchor: button.globalRect,
        entries: [
          AttachMenuEntry(
            id: 'more-add',
            label: strings.addItems,
            onSelected: (_) => box.pickAndAdd(),
          ),
          if (hasMedia && options.asFiles)
            AttachMenuEntry(
              id: 'more-as-media',
              label: strings.sendAsMedia,
              onSelected: (_) async => box.asFiles = false,
            )
          else if (shown.sendAsFile)
            AttachMenuEntry(
              id: 'more-as-files',
              label: many ? strings.sendAsFiles : strings.sendAsFile,
              onSelected: (_) async => box.asFiles = true,
            ),
          if (groupable)
            AttachMenuEntry(
              id: options.grouped ? 'more-ungroup' : 'more-group',
              label: options.grouped ? strings.ungroupAll : strings.groupAll,
              onSelected: (_) async => box.grouped = !options.grouped,
            ),
          if (shown.spoiler)
            AttachMenuEntry(
              id: 'more-spoiler',
              label: box.panel.allSpoilered
                  ? strings.disableSpoiler
                  : strings.enableSpoiler,
              onSelected: (_) async =>
                  box.panel.runOverflow(AttachOverflowItem.spoiler),
            ),
          if (shown.captionAbove)
            AttachMenuEntry(
              id: 'more-caption',
              label: options.captionAbove
                  ? strings.captionBelow
                  : strings.captionAbove,
              onSelected: (_) async =>
                  box.panel.runOverflow(AttachOverflowItem.captionAbove),
            ),
        ],
      ),
    );
  }
}
