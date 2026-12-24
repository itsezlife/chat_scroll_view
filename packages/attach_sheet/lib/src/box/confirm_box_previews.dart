import 'dart:async';
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controller.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_dialogs.dart';
import 'package:attach_sheet/src/box/confirm_box_group.dart';
import 'package:attach_sheet/src/box/confirm_box_pictures.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/policy/attach_panel_style.dart';
import 'package:attach_sheet/src/policy/confirm_box_part_styles.dart';
import 'package:attach_sheet/src/policy/confirm_box_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedMark;

/// The previews of a confirm box: the send plan's groups, as they will go.
class ConfirmBoxPreviews extends StatelessWidget {
  /// The previews of the box in scope, [width] wide.
  const ConfirmBoxPreviews({
    required this.width,
    required this.slots,
    super.key,
  });

  /// How wide they are.
  final double width;

  /// The host's parts.
  final ConfirmBoxSlots slots;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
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
    final children = [
      for (final send in sends)
        ...switch (send) {
          PlannedSend$Group(:final items, form: SendForm.media) => [
            _Group(items: items, width: width, slots: slots),
          ],
          PlannedSend$Single(:final item, form: SendForm.media) => [
            _Single(item: item, width: width, slots: slots),
          ],
          PlannedSend$Group(:final items) => [
            for (final item in items)
              _FileRow(item: item, width: width, slots: slots),
          ],
          PlannedSend$Single(:final item) => [
            _FileRow(item: item, width: width, slots: slots),
          ],
          PlannedSend$Text() => const <Widget>[],
        },
    ];
    return Column(
      key: const ValueKey('confirm-box-blocks'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) SizedBox(height: style.blockSpacing),
          child,
        ],
      ],
    );
  }
}

/// The picture of one item: the edit's when it has one, else the host's, else
/// the picked file's, drawn as every picture of the app is.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.item, required this.slots});

  final AttachItem item;
  final ConfirmBoxSlots slots;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    if (ConfirmBoxPictures.editedOf(item) case final picture?) {
      return _Picture(picture: picture, kind: item.kind, isEdited: true);
    }
    if (slots.thumbnail case final builder?) return builder(context, item);
    if (box.pictures.of(item) case final picture?) {
      return _Picture(picture: picture, kind: item.kind);
    }
    final palette = ChromeThemeScope.paletteOf(context);
    return ColoredBox(
      color: palette.surfaceDim,
      child: Center(
        child: Icon(
          ConfirmBoxKindIcon.iconOf(item.kind),
          size: box.style.row.iconSize,
          color: palette.iconIdle,
        ),
      ),
    );
  }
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
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final mark = box.style.mark;
    return Semantics(
      label: widget.isEdited
          ? ChromeStringsScope.attachOf(context).libraryEdited
          : null,
      child: ColoredBox(
        color: palette.surfaceDim,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final preset = AssetPresets.media(
              size: constraints.biggest,
              devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
              profile: const AssetProfile(fit: AssetFit.cover),
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                _SizeReader(
                  content: widget.picture.key,
                  preset: preset,
                  onSize: box.pictures.learn,
                  child: AssetView(
                    content: widget.picture.key,
                    preset: preset,
                    placeholder: ConfirmBoxKindIcon(
                      widget.kind,
                      size: box.style.row.iconSize,
                    ),
                    placeholderTint: palette.iconIdle,
                  ),
                ),
                if (widget.isEdited)
                  PositionedDirectional(
                    start: mark.inset,
                    bottom: mark.inset,
                    child: DecoratedBox(
                      key: const ValueKey('confirm-box-edited'),
                      // Seen on a light photo too.
                      decoration: BoxDecoration(
                        color: colors.mark,
                        borderRadius: BorderRadius.circular(mark.radius),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(mark.padding),
                        child: EditedMark(
                          color: colors.onMark,
                          size: mark.iconSize,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Tells the size of a picture once the pipeline has it: the intake reads
/// none, and the box lays a picture out by it.
class _SizeReader extends StatefulWidget {
  const _SizeReader({
    required this.content,
    required this.preset,
    required this.onSize,
    required this.child,
  });

  final MediaKey content;
  final AssetPreset preset;
  final void Function(MediaKey content, Size size) onSize;
  final Widget child;

  @override
  State<_SizeReader> createState() => _SizeReaderState();
}

class _SizeReaderState extends State<_SizeReader> {
  AssetBinding? _binding;
  AssetCacheScope? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AssetCacheProvider.of(context);
    if (identical(scope, _scope)) return;
    _scope = scope;
    _attach();
  }

  @override
  void didUpdateWidget(_SizeReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content ||
        oldWidget.preset != widget.preset) {
      _attach();
    }
  }

  void _attach() {
    _detach();
    _binding = _scope!.attach(
      widget.content,
      widget.preset.spec,
      widget.preset.profile,
    )..addListener(_read);
    _read();
  }

  void _detach() {
    _binding
      ?..removeListener(_read)
      ..detach();
    _binding = null;
  }

  void _read() {
    final size = _scope?.pictureSizeOf(widget.content);
    if (size == null || size.isEmpty) return;
    final content = widget.content;
    // The answer changes the layout this may be part of.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) widget.onSize(content, size);
      })
      ..ensureVisualUpdate();
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The icon of an item's kind, in the middle of the place of its picture.
@immutable
final class ConfirmBoxKindIcon extends AssetPaintable {
  /// The icon of [kind], [size] large.
  const ConfirmBoxKindIcon(this.kind, {required this.size});

  /// The kind.
  final AttachKind kind;

  /// The size of its glyph.
  final double size;

  /// The glyph of [kind].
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
          fontSize: size,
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
      other is ConfirmBoxKindIcon && other.kind == kind && other.size == size;

  @override
  int get hashCode => Object.hash(kind, size);
}

/// A photo or a video on its own.
class _Single extends StatelessWidget {
  const _Single({required this.item, required this.width, required this.slots});

  final AttachItem item;
  final double width;
  final ConfirmBoxSlots slots;

  @override
  Widget build(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.single;
    return ListenableBuilder(
      listenable: box.pictures,
      builder: (context, _) {
        final picture = style.fit(box.pictures.sizeOf(item), width);
        final size = Size(width, math.max(picture.height, style.minHeight));
        return ConfirmBoxItemFrame(
          item: item,
          size: size,
          slots: slots,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(style.radius),
            child: ColoredBox(
              color: colors.strip,
              child: SizedBox.fromSize(
                key: ValueKey('confirm-box-single-${item.id}'),
                size: size,
                child: Center(
                  child: SizedBox.fromSize(
                    key: ValueKey('confirm-box-picture-${item.id}'),
                    size: picture,
                    child: _Thumb(item: item, slots: slots),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A media group in the places the host's layout gives, reordered by drag
/// where the family allows.
class _Group extends StatefulWidget {
  const _Group({required this.items, required this.width, required this.slots});

  final List<AttachItem> items;
  final double width;
  final ConfirmBoxSlots slots;

  @override
  State<_Group> createState() => _GroupState();
}

class _GroupState extends State<_Group> {
  int? _from;
  double _dx = 0;
  int? _settling;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final layout = widget.slots.groupLayout ?? ConfirmBoxGroup.squares;
    return ListenableBuilder(
      listenable: box.pictures,
      builder: (context, _) => _places(
        context,
        layout([
          for (final item in widget.items) box.pictures.sizeOf(item),
        ], widget.width),
      ),
    );
  }

  int _target(ConfirmBoxGroup group, int from) => switch (group.places) {
    final places when from < places.length => group.nearest(
      places[from].center + Offset(_dx, 0),
    ),
    _ => from,
  };

  Widget _places(BuildContext context, ConfirmBoxGroup group) {
    final reorder = ConfirmBoxScope.of(context).box.policy.boxReorder;
    final from = _from;
    final to = from == null ? null : _target(group, from);
    int slotOf(int index) {
      if (from == null || to == null || index == from) return index;
      if (from < to && index > from && index <= to) return index - 1;
      if (from > to && index < from && index >= to) return index + 1;
      return index;
    }

    return SizedBox(
      key: const ValueKey('confirm-box-strip'),
      width: widget.width,
      height: group.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < widget.items.length; i++)
            if (i == from)
              Positioned.fromRect(
                rect: group.places[i].translate(_dx, 0),
                child: _thumbAt(context, group, i, isDragged: true),
              )
            else
              AnimatedPositioned.fromRect(
                duration: _settling == i
                    ? (reorder?.settle.duration ?? Duration.zero)
                    : (reorder?.neighbours.duration ?? Duration.zero),
                curve: reorder?.neighbours.curve ?? Curves.linear,
                rect: group.places[slotOf(i)],
                child: _thumbAt(context, group, i, isDragged: false),
              ),
        ],
      ),
    );
  }

  Widget _thumbAt(
    BuildContext context,
    ConfirmBoxGroup group,
    int i, {
    required bool isDragged,
  }) {
    final box = ConfirmBoxScope.of(context).box;
    final reorder = box.policy.boxReorder;
    final item = widget.items[i];
    final shrink = isDragged ? (reorder?.shrink ?? 0) : 0.0;
    final thumb = ConfirmBoxItemFrame(
      item: item,
      size: group.places[i].size,
      slots: widget.slots,
      child: AnimatedPadding(
        duration: reorder?.lift.duration ?? Duration.zero,
        curve: reorder?.lift.curve ?? Curves.linear,
        padding: EdgeInsets.all(shrink),
        child: SizedBox.expand(
          key: ValueKey('confirm-box-thumb-${item.id}'),
          child: _Thumb(item: item, slots: widget.slots),
        ),
      ),
    );
    if (reorder == null || !box.style.reorders) return thumb;
    return GestureDetector(
      onHorizontalDragStart: (_) => setState(() {
        _from = i;
        _dx = 0;
      }),
      onHorizontalDragUpdate: (d) => setState(() => _dx += d.delta.dx),
      onHorizontalDragEnd: (_) => _drop(group),
      onHorizontalDragCancel: () => _drop(group),
      child: thumb,
    );
  }

  void _drop(ConfirmBoxGroup group) {
    final from = _from;
    if (from == null) return;
    final to = _target(group, from);
    setState(() {
      _from = null;
      _dx = 0;
      _settling = to;
    });
    if (to == from) return;
    // The group is a part of the selection: move by the items' places in it.
    final selection = ConfirmBoxScope.of(context).box.selection;
    final ids = [for (final item in selection.items) item.id];
    selection.reorder(
      ids.indexOf(widget.items[from].id),
      ids.indexOf(widget.items[to].id),
    );
  }
}

/// One item with its actions: the family's buttons over [child], a click that
/// edits a picture and, on the desktop, the menu under a right click.
class ConfirmBoxItemFrame extends StatefulWidget {
  /// The frame of [item], [size] large.
  const ConfirmBoxItemFrame({
    required this.item,
    required this.size,
    required this.slots,
    required this.child,
    this.rowButtons,
    super.key,
  });

  /// The item.
  final AttachItem item;

  /// The size of [child].
  final Size size;

  /// The host's parts.
  final ConfirmBoxSlots slots;

  /// The buttons of a file row, in place of the pill.
  final ConfirmBoxRowButtonsStyle? rowButtons;

  /// What the item is drawn as.
  final Widget child;

  @override
  State<ConfirmBoxItemFrame> createState() => _ConfirmBoxItemFrameState();
}

class _ConfirmBoxItemFrameState extends State<ConfirmBoxItemFrame> {
  bool _hover = false;

  AttachItem get _item => widget.item;

  // The keys open the menu of the one item of an edit.
  ConfirmBoxController? _box;

  final GlobalKey _$dots = GlobalKey();

  void _openItemMenu() => _menu((_$dots.currentContext ?? context).globalRect);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final box = ConfirmBoxScope.of(context).box;
    if (box.editStyle != null) (_box = box).itemMenu = _openItemMenu;
  }

  @override
  void dispose() {
    if (_box?.itemMenu == _openItemMenu) _box?.itemMenu = null;
    super.dispose();
  }

  void _delete() => ConfirmBoxScope.of(context).box.remove(_item.id);

  void _edit() {
    final box = ConfirmBoxScope.of(context).box;
    unawaited(ConfirmBoxScope.over(context, () => box.edit(context, _item)));
  }

  void _toggleSpoiler() => ConfirmBoxScope.of(
    context,
  ).box.selection.update(_item.id, (i) => i.copyWith(spoiler: !i.spoiler));

  void _menu(Rect anchor) {
    final box = ConfirmBoxScope.of(context).box;
    final strings = ChromeStringsScope.attachOf(context);
    final limits = box.selection.limits;
    final item = _item;
    final isMedia = item.kind.isMedia;
    unawaited(
      ConfirmBoxScope.menu(
        context,
        anchor: anchor,
        entries: [
          AttachMenuEntry(
            id: 'item-replace',
            label: strings.replaceItem,
            onSelected: (_) => box.replace(item.id),
          ),
          if (box.canEdit(item))
            AttachMenuEntry(
              id: 'item-edit',
              label: strings.editItem,
              onSelected: (_) async => _edit(),
            ),
          if (box.isFile(item))
            AttachMenuEntry(
              id: 'item-rename',
              label: strings.box.renameFile,
              onSelected: (context) => ConfirmBoxScope.over(
                context,
                () => ConfirmBoxDialogs.rename(context, box, item),
              ),
            ),
          if (box.canCaption(item))
            AttachMenuEntry(
              id: 'item-caption',
              label: strings.box.editCaption,
              onSelected: (context) => ConfirmBoxScope.over(
                context,
                () => ConfirmBoxDialogs.caption(context, box, item),
              ),
            ),
          if (isMedia && !box.isFile(item) && limits.spoilerAllowed)
            AttachMenuEntry(
              id: 'item-spoiler',
              label: strings.enableSpoiler,
              checked: item.spoiler,
              onSelected: (_) async => _toggleSpoiler(),
            ),
          if (isMedia && !box.isFile(item) && limits.timerAllowed)
            AttachMenuEntry(
              id: 'item-timer',
              label: strings.setTimer,
              onSelected: (context) async {
                final timer = await box.host.pickTimer(context);
                if (timer == null || !box.isOpen) return;
                box.selection.update(item.id, (i) => i.copyWith(timer: timer));
              },
            ),
          // An edit has no send menu to choose it in.
          if (box.editStyle != null)
            ...AttachMenu.sendEntries(
              context,
              box.panel,
              only: const {AttachSendMenuItem.highQuality},
            ),
          ...?widget.slots.itemEntries?.call(context, item),
          if (box.editStyle == null)
            AttachMenuEntry(
              id: 'item-delete',
              label: strings.deleteItem,
              onSelected: (_) async => _delete(),
            ),
        ],
      ),
    );
  }

  List<_ItemButton> _buttons(BuildContext context, {required Color press}) {
    final box = ConfirmBoxScope.of(context).box;
    final strings = ChromeStringsScope.attachOf(context);
    final item = _item;
    return [
      if (box.style.itemActions == ConfirmBoxItemActions.pillAndMenu)
        _ItemButton(
          key: ValueKey('confirm-box-menu-${item.id}'),
          icon: const ChromeIcon(ChromeIconId.more),
          label: strings.moreOptions,
          press: press,
          anchor: _$dots,
          onTap: (button) => _menu(button.globalRect),
        )
      else ...[
        if (box.canEdit(item))
          _ItemButton(
            key: ValueKey('confirm-box-edit-${item.id}'),
            icon: const ChromeIcon(ChromeIconId.edit),
            label: strings.editItem,
            press: press,
            onTap: (_) => _edit(),
          ),
        if (item.kind.isMedia)
          _ItemButton(
            key: ValueKey('confirm-box-spoiler-${item.id}'),
            icon: const Icon(Icons.blur_on),
            label: item.spoiler
                ? strings.disableSpoiler
                : strings.enableSpoiler,
            press: press,
            onTap: (_) => _toggleSpoiler(),
          ),
      ],
      if (box.editStyle == null)
        _ItemButton(
          key: ValueKey('confirm-box-delete-${item.id}'),
          icon: box.style.itemActions == ConfirmBoxItemActions.pillAndMenu
              ? const ChromeIcon(ChromeIconId.close)
              : const Icon(Icons.delete_outline),
          label: strings.deleteItem,
          press: press,
          onTap: (_) => _delete(),
        ),
    ];
  }

  Widget? _buildButtons(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    if (widget.rowButtons case final style?) {
      return PositionedDirectional(
        top: style.top,
        end: 0,
        child: IconTheme.merge(
          data: IconThemeData(size: style.iconSize, color: colors.icon),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final button in _buttons(context, press: colors.press))
                SizedBox.square(dimension: style.extent, child: button),
            ],
          ),
        ),
      );
    }
    final style = box.style.pill;
    final buttons = _buttons(context, press: colors.pillPress);
    final axis = style.axisFor(widget.size, buttons: buttons.length);
    if (axis == null) return null;
    final reaches =
        axis == Axis.horizontal && ChromeInputClass.of(context).isTouch;
    final inset = reaches ? 0.0 : style.insetFor(widget.size, axis: axis);
    return PositionedDirectional(
      top: inset,
      end: inset,
      child: IconTheme.merge(
        data: IconThemeData(size: style.iconSize, color: colors.onPill),
        child: _Pill(
          buttons: buttons,
          style: style,
          color: colors.pill,
          axis: axis,
          reaches: reaches,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final actions = box.style.itemActions;
    final showsButtons = switch (actions) {
      ConfirmBoxItemActions.pillAndMenu => true,
      ConfirmBoxItemActions.hoverPill => _hover,
    };
    final hasMenu = actions == ConfirmBoxItemActions.pillAndMenu;
    final edits = hasMenu && box.canEdit(_item);
    return SizedBox.fromSize(
      size: widget.size,
      child: MouseRegion(
        cursor: edits ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: edits ? _edit : null,
          onSecondaryTapUp: hasMenu
              ? (d) => _menu(d.globalPosition & const Size(1, 1))
              : null,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: widget.child),
              if (showsButtons) ?_buildButtons(context),
            ],
          ),
        ),
      ),
    );
  }
}

/// The buttons of an item, over its corner. Under a finger each takes the
/// touches around it too, as far as the item and the button beside it allow.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.buttons,
    required this.style,
    required this.color,
    required this.axis,
    required this.reaches,
  });

  final List<_ItemButton> buttons;
  final ConfirmBoxPillStyle style;
  final Color color;
  final Axis axis;
  final bool reaches;

  @override
  Widget build(BuildContext context) {
    final button = axis == Axis.horizontal
        ? Size(style.button, style.height)
        : Size(style.standingWidth, style.standingButton);
    EdgeInsetsDirectional reachOf(int index) => EdgeInsetsDirectional.only(
      top: style.inset,
      bottom: style.touch - style.height - style.inset,
      start: index == 0 ? style.touch - style.button : 0,
      end: index == buttons.length - 1 ? style.inset : 0,
    );
    final inset = reaches ? style.inset : 0.0;
    return Stack(
      children: [
        PositionedDirectional(
          top: inset,
          end: inset,
          width: button.width * (axis == Axis.horizontal ? buttons.length : 1),
          height: button.height * (axis == Axis.vertical ? buttons.length : 1),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(
                (axis == Axis.horizontal ? button.height : button.width) / 2,
              ),
            ),
          ),
        ),
        Flex(
          direction: axis,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, child) in buttons.indexed)
              if (reaches)
                Builder(
                  builder: (context) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: () => child.onTap(context),
                    child: Padding(
                      padding: reachOf(index),
                      child: SizedBox.fromSize(size: button, child: child),
                    ),
                  ),
                )
              else
                SizedBox.fromSize(size: button, child: child),
          ],
        ),
      ],
    );
  }
}

/// A glyph of an item's buttons; [onTap] gets the button's own context, for a
/// menu that opens from it.
class _ItemButton extends StatelessWidget {
  const _ItemButton({
    required this.icon,
    required this.label,
    required this.press,
    required this.onTap,
    this.anchor,
    super.key,
  });

  final Key? anchor;
  final Widget icon;
  final String label;
  final Color press;
  final void Function(BuildContext button) onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: LayoutBuilder(
      builder: (context, constraints) => ChromeInk(
        color: press,
        circleRadius: constraints.biggest.shortestSide / 2,
        onTap: () => onTap(context),
        child: SizedBox.expand(
          key: anchor,
          child: Center(child: icon),
        ),
      ),
    ),
  );
}

/// A file: its picture or its kind, its name and size, and the first line of
/// its own caption.
class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.item,
    required this.width,
    required this.slots,
  });

  final AttachItem item;
  final double width;
  final ConfirmBoxSlots slots;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    return ListenableBuilder(
      listenable: ListenableBridge(box.selection.captionChanges),
      builder: (context, _) =>
          _build(context, box.selection.ownCaptionOf(item.id)?.plain),
    );
  }

  Widget _build(BuildContext context, String? caption) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.row;
    final face = ChromeTypography.of(context);
    final hasPicture = slots.thumbnail != null || box.pictures.of(item) != null;
    final layout = hasPicture ? style.picture : style.icon;
    final captionStyle = face
        .copyWith(color: colors.title)
        .merge(style.caption);
    final hasCaption = caption != null && caption.trim().isNotEmpty;
    final captionHeight = hasCaption
        ? MediaQuery.textScalerOf(context).scale(captionStyle.fontSize!) *
              style.captionLine
        : 0.0;
    final buttons = style.buttons;
    final taken = buttons == null
        ? 0.0
        : buttons.extent * _buttonCount + buttons.gap;
    final nameStyle = face.copyWith(color: colors.title).merge(style.name);
    Widget name = _MiddleText(item.facts.name ?? '', style: nameStyle);
    if (box.style.itemActions == ConfirmBoxItemActions.pillAndMenu &&
        box.isFile(item)) {
      name = Semantics(
        button: true,
        child: ChromeInk(
          key: ValueKey('confirm-box-name-${item.id}'),
          color: colors.press,
          borderRadius: BorderRadius.circular(style.picture.radius),
          onTap: () => unawaited(
            ConfirmBoxScope.over(
              context,
              () => ConfirmBoxDialogs.rename(context, box, item),
            ),
          ),
          child: name,
        ),
      );
    }
    return ConfirmBoxItemFrame(
      key: ValueKey('confirm-box-row-${item.id}'),
      item: item,
      size: Size(
        width,
        layout.height + (hasCaption ? style.captionGap + captionHeight : 0),
      ),
      slots: slots,
      rowButtons: buttons,
      child: Stack(
        children: [
          PositionedDirectional(
            start: 0,
            top: (layout.height - layout.leading) / 2,
            width: layout.leading,
            height: layout.leading,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(layout.radius),
              child: hasPicture || !style.iconOnAccent
                  ? _Thumb(item: item, slots: slots)
                  : ColoredBox(
                      color: colors.accent,
                      child: Icon(
                        ConfirmBoxKindIcon.iconOf(item.kind),
                        size: style.iconSize,
                        color: colors.onAccent,
                      ),
                    ),
            ),
          ),
          PositionedDirectional(
            start: layout.leading + layout.gap,
            end: taken,
            top: layout.nameTop ?? 0,
            height: layout.nameTop == null ? layout.height : null,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: layout.nameTop == null ? null : 1,
              child: name,
            ),
          ),
          if ((style.status, item.effectiveByteSize) case (
            final status?,
            final bytes?,
          ))
            PositionedDirectional(
              start: layout.leading + layout.gap,
              end: taken,
              top: layout.statusTop,
              child: Text(
                ChromeStringsScope.of(context).media.size(bytes),
                key: ValueKey('confirm-box-size-${item.id}'),
                maxLines: 1,
                style: face.copyWith(color: colors.muted).merge(status),
              ),
            ),
          if (hasCaption)
            PositionedDirectional(
              start: 0,
              end: 0,
              top: layout.height + style.captionGap,
              child: Text(
                caption.trim().replaceAll(_lines, ' '),
                key: ValueKey('confirm-box-row-caption-${item.id}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: captionStyle.copyWith(height: style.captionLine),
              ),
            ),
        ],
      ),
    );
  }

  static const int _buttonCount = 2;
  static final RegExp _lines = RegExp(r'\s*\n\s*');
}

/// One line that loses its middle where it does not fit, so the ending of a
/// file name stays.
class _MiddleText extends StatelessWidget {
  const _MiddleText(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => Text(
        _fit(constraints.maxWidth, scaler, direction),
        semanticsLabel: text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: style,
      ),
    );
  }

  String _fit(double width, TextScaler scaler, TextDirection direction) {
    final painter = TextPainter(
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    );
    bool fits(String text) {
      painter
        ..text = TextSpan(text: text, style: style)
        ..layout();
      return painter.width <= width;
    }

    try {
      if (fits(text)) return text;
      final letters = text.characters.toList();
      String cut(int kept) {
        final start = (kept / 2).ceil();
        return '${letters.take(start).join()}…'
            '${letters.skip(letters.length - (kept - start)).join()}';
      }

      var low = 0;
      var high = letters.length - 1;
      while (low < high) {
        final kept = (low + high + 1) ~/ 2;
        if (fits(cut(kept))) {
          low = kept;
        } else {
          high = kept - 1;
        }
      }
      return cut(low);
    } finally {
      painter.dispose();
    }
  }
}
