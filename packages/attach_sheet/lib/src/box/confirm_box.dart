import 'dart:async';
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controller.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/policy/attach_panel_style.dart';
import 'package:attach_sheet/src/policy/confirm_box_style.dart';
import 'package:attach_sheet/src/sheet/attach_outcome.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/services.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedMark;

/// Draws a send group's media in the box: the host's album layout (the
/// chat's message mosaic) for [items] laid out [width] wide.
typedef GroupPreviewBuilder =
    Widget Function(BuildContext context, List<AttachItem> items, double width);

/// Draws one item's picture in the box; the host's (from the intake file).
typedef ItemThumbnailBuilder =
    Widget Function(BuildContext context, AttachItem item);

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
  static Future<AttachOutcome> show(
    BuildContext context, {
    required ConfirmBoxController controller,
    GroupPreviewBuilder? groupPreview,
    ItemThumbnailBuilder? thumbnail,
    VoidCallback? onGone,
  }) async {
    final style = controller.style;
    final speed = ChromeMotionScope.of(context).speed;
    SurfaceKeyboard.closeForOpen();
    final route = PageRouteBuilder<AttachOutcome>(
      opaque: false,
      barrierDismissible: style.dismissesOnOutsideTap,
      barrierColor: Color.fromRGBO(0, 0, 0, style.dimOpacity),
      transitionDuration: speed.scale(style.open.duration),
      reverseTransitionDuration: speed.scale(style.close.duration),
      transitionsBuilder: (context, animation, _, child) {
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
      pageBuilder: (context, _, _) => ChromeTextRoot(
        child: ConfirmBoxView(
          controller: controller,
          groupPreview: groupPreview,
          thumbnail: thumbnail,
        ),
      ),
    );
    if (onGone != null) {
      // The route completes in the frame that takes its page off the tree: the
      // page lets go of the controller at that frame's end.
      route.completed
          .whenComplete(
            () => WidgetsBinding.instance
              ..addPostFrameCallback((_) => onGone())
              ..ensureVisualUpdate(),
          )
          .ignore();
    }
    final outcome = await Navigator.of(context).push(route);
    return outcome ??
        AttachOutcome.cancelled(controller.panel.caption.richText);
  }
}

/// The box itself, for [ConfirmBox.show] (and tests).
class ConfirmBoxView extends StatefulWidget {
  /// The box of [controller].
  const ConfirmBoxView({
    required this.controller,
    this.groupPreview,
    this.thumbnail,
    super.key,
  });

  /// The box's state.
  final ConfirmBoxController controller;

  /// The host's media group layout; null for a plain thumbnail strip.
  final GroupPreviewBuilder? groupPreview;

  /// The host's item pictures; null for the picked file's own, drawn by the
  /// asset pipeline (`IntakeItems.route`).
  final ItemThumbnailBuilder? thumbnail;

  @override
  State<ConfirmBoxView> createState() => _ConfirmBoxViewState();
}

class _ConfirmBoxViewState extends State<ConfirmBoxView> {
  final FocusNode _$keys = FocusNode(debugLabel: 'ConfirmBox');

  ConfirmBoxController get _box => widget.controller;
  ConfirmBoxStyle get _style => _box.style;

  @override
  void initState() {
    super.initState();
    _box.sendHandler = (request) => unawaited(_sent(request));
    _box.selection.changes.addListener(_selectionChanged);
    _box.panel.options.addListener(_rebuild);
    _box.remember.addListener(_rebuild);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _box.panel.caption.focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _box.sendHandler = null;
    _box.selection.changes.removeListener(_selectionChanged);
    _box.panel.options.removeListener(_rebuild);
    _box.remember.removeListener(_rebuild);
    _$keys.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _selectionChanged() {
    if (!mounted) return;
    // Deleting the last item closes the box and returns the caption.
    if (_box.selection.isEmpty) {
      _cancel();
      return;
    }
    setState(() {});
  }

  Future<void> _sent(SendRequest request) async {
    if (_box.preparing.value != null) return;
    _box.remembered(request.options);
    final preparation = _box.preparation;
    if (preparation == null) {
      Navigator.of(context).pop(AttachOutcome.send(request));
      return;
    }
    // Send waits for every item to be prepared, but for the edited videos: the
    // message shows how far those are.
    _box.preparing.value = 0;
    final prepared = await preparation.prepareAll(
      request,
      leavesEditedVideos: true,
      onProgress: (share) {
        if (mounted) _box.preparing.value = share;
      },
    );
    if (!mounted) return;
    _box.preparing.value = null;
    Navigator.of(context).pop(AttachOutcome.send(request, prepared: prepared));
  }

  void _cancel() => Navigator.of(
    context,
  ).pop(AttachOutcome.cancelled(_box.panel.caption.richText));

  bool get _composing {
    final value = _box.panel.caption.text.value;
    return value.composing.isValid && !value.composing.isCollapsed;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (key == LogicalKeyboardKey.escape) {
      _cancel();
      return KeyEventResult.handled;
    }
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !keys.isShiftPressed) {
      // Never while an input method is composing.
      if (_composing) return KeyEventResult.ignored;
      _box.panel.send();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyO &&
        (keys.isControlPressed || keys.isMetaPressed)) {
      unawaited(_box.pickAndAdd());
      return KeyEventResult.handled;
    }
    if (_style.printableKeyFocusesCaption &&
        !_box.panel.caption.focusNode.hasFocus &&
        (event.character?.trim().isNotEmpty ?? false) &&
        !keys.isControlPressed &&
        !keys.isMetaPressed) {
      _box.panel.caption.focusNode.requestFocus();
    }
    return KeyEventResult.ignored;
  }

  String _title(AttachStrings strings) {
    final items = _box.selection.items;
    final n = items.length;
    final asFiles = _box.panel.options.value.asFiles;
    final allMedia = !asFiles && items.every((i) => i.effectiveKind.isMedia);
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
        return allMedia ? strings.photosSelected(n) : strings.filesSelected(n);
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
    final strings = ChromeStringsScope.attachOf(context);
    final palette = ChromeThemeScope.paletteOf(context);
    final tokens = ChromeThemeScope.attachOf(context);
    final size = MediaQuery.sizeOf(context);
    final maxHeight = math.min(
      _style.maxHeight ?? double.infinity,
      size.height - 48,
    );
    return Focus(
      focusNode: _$keys,
      onKeyEvent: _key,
      child: Center(
        // The box's text is the chrome face over whatever theme the route
        // finds; the Material is for the checkboxes' and the bar's inks.
        child: Material(
          type: MaterialType.transparency,
          child: ChromeSheetRoot(
            avoidsKeyboard: false,
            child: Container(
              key: const ValueKey('confirm-box'),
              width: math.min(_style.width, size.width - 16),
              constraints: BoxConstraints(maxHeight: maxHeight),
              decoration: BoxDecoration(
                color: tokens.background,
                borderRadius: BorderRadius.circular(_style.radius),
                boxShadow: [BoxShadow(color: palette.shadow, blurRadius: 24)],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(strings, palette),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: (_style.width - _style.previewWidth) / 2,
                      ),
                      child: _Blocks(
                        box: _box,
                        groupPreview: widget.groupPreview,
                        thumbnail: widget.thumbnail,
                      ),
                    ),
                  ),
                  if (_style.options == ConfirmBoxOptions.checkboxes)
                    _Checkboxes(box: _box, strings: strings, palette: palette),
                  ValueListenableBuilder<double?>(
                    valueListenable: _box.preparing,
                    builder: (context, share, _) => share == null
                        ? const SizedBox.shrink()
                        : LinearProgressIndicator(
                            key: const ValueKey('confirm-box-preparing'),
                            value: share,
                            minHeight: 2,
                            color: palette.accent,
                            backgroundColor: palette.surfaceDim,
                          ),
                  ),
                  AttachCaptionBar(controller: _box.panel),
                  if (_style.options == ConfirmBoxOptions.checkboxes)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: _TextButton(
                        key: const ValueKey('confirm-box-cancel'),
                        label: strings.cancelAction,
                        palette: palette,
                        onTap: _cancel,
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

  Widget _header(AttachStrings strings, ChromePalette palette) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            _title(strings),
            key: const ValueKey('confirm-box-title'),
            style: ChromeTypography.of(context).copyWith(
              color: palette.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (_style.options == ConfirmBoxOptions.moreMenu)
          GestureDetector(
            key: const ValueKey('confirm-box-more'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _openMore(strings),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(Icons.more_vert, color: palette.iconIdle),
            ),
          ),
      ],
    ),
  );

  void _openMore(AttachStrings strings) {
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
    final anchor =
        (context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero) &
        const Size(1, 1);
    unawaited(
      AttachMenu.show(
        context,
        anchor: anchor.translate(_style.width - 8, 40),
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

class _Checkboxes extends StatelessWidget {
  const _Checkboxes({
    required this.box,
    required this.strings,
    required this.palette,
  });

  final ConfirmBoxController box;
  final AttachStrings strings;
  final ChromePalette palette;

  @override
  Widget build(BuildContext context) {
    final shown = box.visibility;
    final options = box.panel.options.value;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (shown.groupCheckbox)
            _Check(
              key: const ValueKey('confirm-box-group'),
              label: strings.groupItems,
              value: options.grouped,
              palette: palette,
              onChanged: (v) => box.grouped = v,
            ),
          if (shown.asDocumentsCheckbox)
            _Check(
              key: const ValueKey('confirm-box-as-documents'),
              label: strings.sendAsDocuments,
              value: options.asFiles,
              palette: palette,
              onChanged: (v) => box.asFiles = v,
            ),
          if (shown.remember)
            _Check(
              key: const ValueKey('confirm-box-remember'),
              label: strings.remember,
              value: box.remember.value,
              palette: palette,
              onChanged: (v) => box.remember.value = v,
            ),
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({
    required this.label,
    required this.value,
    required this.palette,
    required this.onChanged,
    super.key,
  });

  final String label;
  final bool value;
  final ChromePalette palette;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: value,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: value ? palette.accent : null,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: palette.accent, width: 1.5),
              ),
              child: value
                  ? Icon(Icons.check, size: 14, color: palette.onAccent)
                  : null,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                style: ChromeTypography.of(
                  context,
                ).copyWith(color: palette.onSurface, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TextButton extends StatelessWidget {
  const _TextButton({
    required this.label,
    required this.palette,
    required this.onTap,
    super.key,
  });

  final String label;
  final ChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 20, 14),
      child: Text(
        label,
        style: ChromeTypography.of(
          context,
        ).copyWith(color: palette.accent, fontSize: 15),
      ),
    ),
  );
}

/// The previews: the send plan's groups as the box draws them.
class _Blocks extends StatelessWidget {
  const _Blocks({
    required this.box,
    required this.groupPreview,
    required this.thumbnail,
  });

  final ConfirmBoxController box;
  final GroupPreviewBuilder? groupPreview;
  final ItemThumbnailBuilder? thumbnail;

  @override
  Widget build(BuildContext context) {
    final style = box.style;
    final plan = planSend(
      SendRequest(
        items: box.selection.items,
        caption: RichText.empty,
        options: box.panel.options.value,
      ),
      box.selection.policy,
      box.selection.limits,
    );
    final sends = switch (plan) {
      SendPlan$Ready(:final sends) => sends,
      SendPlan$Rejected() => const <PlannedSend>[],
    };
    final children = <Widget>[];
    for (final send in sends) {
      if (children.isNotEmpty)
        children.add(SizedBox(height: style.blockSpacing));
      switch (send) {
        case PlannedSend$Group(:final items, form: SendForm.media):
          children.add(
            groupPreview?.call(context, items, style.previewWidth) ??
                _Strip(box: box, items: items, thumbnail: thumbnail),
          );
        case PlannedSend$Single(:final item, form: SendForm.media):
          final cap = math.min(
            style.singleMediaMaxHeight.widthShare * style.previewWidth,
            style.singleMediaMaxHeight.cap,
          );
          children.add(
            _ItemFrame(
              box: box,
              item: item,
              child: SizedBox(
                key: ValueKey('confirm-box-single-${item.id}'),
                width: style.previewWidth,
                height: cap,
                child: _Thumb(box: box, item: item, builder: thumbnail),
              ),
            ),
          );
        case PlannedSend$Group(:final items):
          for (final item in items) {
            children.add(_FileRow(box: box, item: item, thumbnail: thumbnail));
          }
        case PlannedSend$Single(:final item):
          children.add(_FileRow(box: box, item: item, thumbnail: thumbnail));
        case PlannedSend$Text():
          break;
      }
    }
    return Column(
      key: const ValueKey('confirm-box-blocks'),
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}

/// The picture of one item: the edit's when it has one, else the host's, else
/// the picked file's, drawn as every picture of the app is.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.box, required this.item, required this.builder});

  final ConfirmBoxController box;
  final AttachItem item;
  final ItemThumbnailBuilder? builder;

  @override
  Widget build(BuildContext context) {
    if (_editedOf(item) case final picture?) {
      return _Picture(picture: picture, kind: item.kind, isEdited: true);
    }
    if (builder case final builder?) return builder(context, item);
    if (box.items.pictureOf(item) case final picture?) {
      return _Picture(picture: picture, kind: item.kind);
    }
    final palette = ChromeThemeScope.paletteOf(context);
    return ColoredBox(
      color: palette.surfaceDim,
      child: Center(
        child: Icon(
          _KindPlaceholder.iconOf(item.kind),
          color: palette.iconIdle,
        ),
      ),
    );
  }

  static MediaDescriptor? _editedOf(AttachItem item) =>
      switch (item.derived?.thumbnailKey) {
        final text? => switch (MediaKey.tryParse(text)) {
          final key? => MediaDescriptor(
            key: key,
            kind: MediaKind.still,
            dimensions: switch (item.effectiveDimensions) {
              final d? => MediaDimensions(d.width, d.height),
              null => null,
            },
          ),
          null => null,
        },
        null => null,
      };
}

/// A picture of the pipeline, with the mark of an edit over an edited one; the
/// icon of its [kind] until it is there, and where it cannot be read.
class _Picture extends StatefulWidget {
  const _Picture({
    required this.picture,
    required this.kind,
    this.isEdited = false,
  });

  final MediaDescriptor picture;
  final AttachKind kind;
  final bool isEdited;

  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  void _tell() => AssetCacheProvider.of(context).know(widget.picture);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tell();
  }

  @override
  void didUpdateWidget(_Picture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.picture != widget.picture) _tell();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return Semantics(
      label: widget.isEdited
          ? ChromeStringsScope.attachOf(context).libraryEdited
          : null,
      child: ColoredBox(
        color: palette.surfaceDim,
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            fit: StackFit.expand,
            children: [
              AssetView(
                content: widget.picture.key,
                preset: AssetPresets.media(
                  size: constraints.biggest,
                  devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                  profile: const AssetProfile(fit: AssetFit.cover),
                ),
                placeholder: _KindPlaceholder(widget.kind),
                placeholderTint: palette.iconIdle,
              ),
              if (widget.isEdited)
                const PositionedDirectional(
                  start: 6,
                  bottom: 6,
                  child: DecoratedBox(
                    key: ValueKey('confirm-box-edited'),
                    // Seen on a light photo too.
                    decoration: BoxDecoration(
                      color: Color(0x73000000),
                      borderRadius: BorderRadius.all(Radius.circular(9)),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(3),
                      child: EditedMark(color: Color(0xFFFFFFFF), size: 12),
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

/// The icon of an item's kind, in the middle of the place of its picture.
@immutable
final class _KindPlaceholder extends AssetPaintable {
  const _KindPlaceholder(this.kind);

  final AttachKind kind;

  static const double _size = 24;

  static IconData iconOf(AttachKind kind) => switch (kind) {
    AttachKind.photo => Icons.image_outlined,
    AttachKind.video || AttachKind.animation => Icons.movie_outlined,
    AttachKind.audio => Icons.music_note_outlined,
    AttachKind.file => Icons.insert_drive_file_outlined,
  };

  @override
  AtlasSprite? get sprite => null;

  @override
  bool get isAnimated => false;

  @override
  bool get isHolding => false;

  @override
  bool restart() => false;

  @override
  void paint(Canvas canvas, Rect rect, AssetPaintContext context) {
    final tint = context.tint;
    if (rect.isEmpty || tint == null) return;
    final icon = iconOf(kind);
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          inherit: false,
          color: tint.withValues(alpha: tint.a * context.opacity),
          fontSize: _size,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
        ),
      ),
    )..layout();
    painter
      ..paint(canvas, rect.center - painter.size.center(Offset.zero))
      ..dispose();
  }

  @override
  void dispose() {}

  @override
  bool operator ==(Object other) =>
      other is _KindPlaceholder && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;
}

/// A media group without the host's layout: a strip of square thumbs, which
/// reorder by drag where the family allows.
class _Strip extends StatefulWidget {
  const _Strip({
    required this.box,
    required this.items,
    required this.thumbnail,
  });

  final ConfirmBoxController box;
  final List<AttachItem> items;
  final ItemThumbnailBuilder? thumbnail;

  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  int? _from;
  double _dx = 0;
  int? _settling;

  static const double _gap = 2;

  double get _extent {
    final width = widget.box.style.previewWidth;
    final n = math.min(widget.items.length, 5);
    return (width - _gap * (n - 1)) / n;
  }

  int _target(int from) => (from + (_dx / (_extent + _gap)).round()).clamp(
    0,
    widget.items.length - 1,
  );

  @override
  Widget build(BuildContext context) {
    final reorder = widget.box.policy.boxReorder;
    final extent = _extent;
    final rows = (widget.items.length / 5).ceil();
    final from = _from;
    final to = from == null ? null : _target(from);
    double leftOf(int slot) => (slot % 5) * (extent + _gap);
    double topOf(int slot) => (slot ~/ 5) * (extent + _gap);
    int slotOf(int index) {
      if (from == null || to == null || index == from) return index;
      if (from < to && index > from && index <= to) return index - 1;
      if (from > to && index < from && index >= to) return index + 1;
      return index;
    }

    return SizedBox(
      key: const ValueKey('confirm-box-strip'),
      width: widget.box.style.previewWidth,
      height: rows * extent + (rows - 1) * _gap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < widget.items.length; i++)
            if (i == from)
              Positioned(
                left: leftOf(i) + _dx,
                top: topOf(i),
                width: extent,
                height: extent,
                child: _thumbAt(i, reorder, dragging: true),
              )
            else
              AnimatedPositioned(
                duration: _settling == i
                    ? (reorder?.settle.duration ?? Duration.zero)
                    : (reorder?.neighbours.duration ?? Duration.zero),
                curve: reorder?.neighbours.curve ?? Curves.linear,
                left: leftOf(slotOf(i)),
                top: topOf(slotOf(i)),
                width: extent,
                height: extent,
                child: _thumbAt(i, reorder, dragging: false),
              ),
        ],
      ),
    );
  }

  Widget _thumbAt(int i, ConfirmBoxReorder? reorder, {required bool dragging}) {
    final item = widget.items[i];
    final shrink = dragging ? (reorder?.shrink ?? 0) : 0.0;
    Widget thumb = _ItemFrame(
      box: widget.box,
      item: item,
      child: AnimatedPadding(
        duration: reorder?.lift.duration ?? Duration.zero,
        curve: reorder?.lift.curve ?? Curves.linear,
        padding: EdgeInsets.all(shrink),
        child: SizedBox.expand(
          key: ValueKey('confirm-box-thumb-${item.id}'),
          child: _Thumb(box: widget.box, item: item, builder: widget.thumbnail),
        ),
      ),
    );
    if (reorder != null && widget.box.style.reorders) {
      thumb = GestureDetector(
        onHorizontalDragStart: (_) => setState(() {
          _from = i;
          _dx = 0;
        }),
        onHorizontalDragUpdate: (d) => setState(() => _dx += d.delta.dx),
        onHorizontalDragEnd: (_) => _drop(),
        onHorizontalDragCancel: _drop,
        child: thumb,
      );
    }
    return thumb;
  }

  void _drop() {
    final from = _from;
    if (from == null) return;
    final to = _target(from);
    setState(() {
      _from = null;
      _dx = 0;
      _settling = to;
    });
    if (to == from) return;
    // The strip is one group; move by the items' places in the selection.
    final selection = widget.box.selection;
    final ids = [for (final item in selection.items) item.id];
    selection.reorder(
      ids.indexOf(widget.items[from].id),
      ids.indexOf(widget.items[to].id),
    );
  }
}

/// A preview with its actions: the family's pill (edit, delete) and, on desktop, a right-click menu.
class _ItemFrame extends StatefulWidget {
  const _ItemFrame({
    required this.box,
    required this.item,
    required this.child,
  });

  final ConfirmBoxController box;
  final AttachItem item;
  final Widget child;

  @override
  State<_ItemFrame> createState() => _ItemFrameState();
}

class _ItemFrameState extends State<_ItemFrame> {
  bool _hover = false;

  ConfirmBoxController get _box => widget.box;

  void _delete() => _box.remove(widget.item.id);

  void _edit() => unawaited(_box.edit(context, widget.item));

  void _menu(Offset at) {
    final strings = ChromeStringsScope.attachOf(context);
    final item = widget.item;
    unawaited(
      AttachMenu.show(
        context,
        anchor: at & const Size(1, 1),
        entries: [
          if (_box.canEdit(item))
            AttachMenuEntry(
              id: 'item-edit',
              label: strings.editItem,
              onSelected: (_) async => _edit(),
            ),
          AttachMenuEntry(
            id: 'item-delete',
            label: strings.deleteItem,
            onSelected: (_) async => _delete(),
          ),
          AttachMenuEntry(
            id: 'item-replace',
            label: strings.replaceItem,
            onSelected: (_) => _box.replace(item.id),
          ),
          if (item.kind.isMedia && _box.selection.limits.spoilerAllowed)
            AttachMenuEntry(
              id: 'item-spoiler',
              label: item.spoiler
                  ? strings.disableSpoiler
                  : strings.enableSpoiler,
              onSelected: (_) async => _box.selection.update(
                item.id,
                (i) => i.copyWith(spoiler: !i.spoiler),
              ),
            ),
          if (item.kind.isMedia && _box.selection.limits.timerAllowed)
            AttachMenuEntry(
              id: 'item-timer',
              label: strings.setTimer,
              onSelected: (context) async {
                final timer = await _box.host.pickTimer(context);
                if (timer == null) return;
                _box.selection.update(item.id, (i) => i.copyWith(timer: timer));
              },
            ),
        ],
      ),
    );
  }

  Widget _buildPill(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    final item = widget.item;
    final inset = ChromeInputClass.of(context).isTouch ? 0.0 : _Pill._inset;
    return PositionedDirectional(
      top: inset,
      end: inset,
      child: _Pill(
        buttons: [
          if (_box.canEdit(item))
            _PillButton(
              key: ValueKey('confirm-box-edit-${item.id}'),
              icon: const ChromeIcon(ChromeIconId.edit),
              label: strings.editItem,
              onTap: _edit,
            ),
          if (_box.style.itemActions == ConfirmBoxItemActions.hoverPill &&
              item.kind.isMedia)
            _PillButton(
              key: ValueKey('confirm-box-spoiler-${item.id}'),
              icon: const Icon(Icons.blur_on),
              label: item.spoiler
                  ? strings.disableSpoiler
                  : strings.enableSpoiler,
              onTap: () => _box.selection.update(
                item.id,
                (i) => i.copyWith(spoiler: !i.spoiler),
              ),
            ),
          _PillButton(
            key: ValueKey('confirm-box-delete-${item.id}'),
            icon: const Icon(Icons.delete_outline),
            label: strings.deleteItem,
            onTap: _delete,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = _box.style;
    final pill = switch (style.itemActions) {
      ConfirmBoxItemActions.pillAndMenu => true,
      ConfirmBoxItemActions.hoverPill => _hover,
    };
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onSecondaryTapUp: style.itemActions == ConfirmBoxItemActions.pillAndMenu
            ? (d) => _menu(d.globalPosition)
            : null,
        child: Stack(children: [widget.child, if (pill) _buildPill(context)]),
      ),
    );
  }
}

/// The buttons of an item, over its corner. Under a finger each takes the
/// touches around it too, as far as the item and the button beside it allow.
class _Pill extends StatelessWidget {
  const _Pill({required this.buttons});

  static const double _inset = 5;
  static const double _height = 26;
  static const double _touch = 44;

  final List<_PillButton> buttons;

  @override
  Widget build(BuildContext context) {
    final isTouch = ChromeInputClass.of(context).isTouch;
    EdgeInsetsDirectional reachOf(int index) => EdgeInsetsDirectional.only(
      top: _inset,
      bottom: _touch - _height - _inset,
      start: index == 0 ? _touch - _PillButton.width : 0,
      end: index == buttons.length - 1 ? _inset : 0,
    );
    return Stack(
      children: [
        PositionedDirectional(
          top: isTouch ? _inset : 0,
          end: isTouch ? _inset : 0,
          width: _PillButton.width * buttons.length,
          height: _height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: ChromeThemeScope.paletteOf(context).shadow,
              borderRadius: BorderRadius.circular(_height / 2),
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, button) in buttons.indexed)
              if (isTouch)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: button.onTap,
                  child: Padding(padding: reachOf(index), child: button),
                )
              else
                button,
          ],
        ),
      ],
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  static const double width = 24;

  final Widget icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: ChromeInk(
      color: const Color(0x40FFFFFF),
      circleRadius: 12,
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: 26,
        child: IconTheme.merge(
          data: const IconThemeData(size: 16, color: Color(0xFFFFFFFF)),
          child: Center(child: icon),
        ),
      ),
    ),
  );
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.box,
    required this.item,
    required this.thumbnail,
  });

  final ConfirmBoxController box;
  final AttachItem item;
  final ItemThumbnailBuilder? thumbnail;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final style = box.style;
    return SizedBox(
      key: ValueKey('confirm-box-row-${item.id}'),
      height: style.fileRowHeight,
      child: _ItemFrame(
        box: box,
        item: item,
        child: Row(
          children: [
            SizedBox.square(
              dimension: style.fileThumb,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: _Thumb(box: box, item: item, builder: thumbnail),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.facts.name ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ChromeTypography.of(
                  context,
                ).copyWith(color: palette.onSurface, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
