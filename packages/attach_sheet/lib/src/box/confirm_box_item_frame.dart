import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_album.dart';
import 'package:attach_sheet/src/box/confirm_box_controller.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_dialogs.dart';
import 'package:attach_sheet/src/box/confirm_box_media.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/panel/attach_timer_box.dart';
import 'package:attach_sheet/src/panel/attach_timer_menu.dart';
import 'package:attach_sheet/src/panel/attach_timer_range.dart';
import 'package:attach_sheet/src/policy/attach_panel_style.dart';
import 'package:attach_sheet/src/policy/attach_timer_style.dart';
import 'package:attach_sheet/src/policy/confirm_box_part_styles.dart';
import 'package:attach_sheet/src/policy/confirm_box_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/rendering.dart';

/// A button over a picture or at the end of a file row.
enum ConfirmBoxItemButton {
  /// Opens the item's menu.
  menu,

  /// Opens it in the editor.
  edit,

  /// Hides it under a spoiler, or shows it again.
  spoiler,

  /// Takes it out of the box.
  delete;

  /// The buttons [item] of [box] has now, in their order.
  static List<ConfirmBoxItemButton> of(
    ConfirmBoxController box,
    AttachItem item,
  ) => [
    ...switch (box.style.itemActions) {
      ConfirmBoxItemActions.pillAndMenu => const [menu],
      ConfirmBoxItemActions.hoverPill => [
        if (box.canEdit(item)) edit,
        if (item.kind.isMedia) spoiler,
      ],
    },
    if (box.editStyle == null) delete,
  ];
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
    this.album,
    this.isHeld = false,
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

  /// The group it is a picture of, whose lift the buttons fade by; null for one
  /// on its own.
  final ConfirmBoxAlbum? album;

  /// Whether it is in the hand.
  final bool isHeld;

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
              onSelected: (context) async => _timerMenu(context, anchor),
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

  void _timerMenu(BuildContext context, Rect anchor) {
    final box = ConfirmBoxScope.of(context).box;
    unawaited(
      ConfirmBoxScope.menu(
        context,
        anchor: anchor,
        heading: AttachTimerMenu.aboutOf(
          ChromeStringsScope.attachOf(context).timer,
          box.panel.policy.panel.timer ?? const AttachTimerStyle(),
        ),
        entries: AttachTimerMenu.entriesOf(
          context,
          timers: box.host.timers,
          current: _item.timer,
          onChosen: (timer) => AttachTimerMenu.set(box.selection, _item, timer),
          onCustom: switch (box.host.timerRange) {
            final range? => (context) => ConfirmBoxScope.over(
              context,
              () => _customTimer(context, box, range),
            ),
            null => null,
          },
        ),
      ),
    );
  }

  Future<void> _customTimer(
    BuildContext context,
    ConfirmBoxController box,
    AttachTimerRange range,
  ) async {
    final item = _item;
    final time = await AttachTimerBox.show(
      context,
      range: range,
      initial: item.timer?.after,
    );
    if (time == null) return;
    AttachTimerMenu.set(box.selection, item, AttachTimer.after(time));
  }

  List<_ItemButton> _buttons(BuildContext context, {required Color press}) {
    final box = ConfirmBoxScope.of(context).box;
    final strings = ChromeStringsScope.attachOf(context);
    final item = _item;
    final isPill = box.style.itemActions == ConfirmBoxItemActions.pillAndMenu;
    return [
      for (final button in ConfirmBoxItemButton.of(box, item))
        switch (button) {
          ConfirmBoxItemButton.menu => _ItemButton(
            key: ValueKey('confirm-box-menu-${item.id}'),
            icon: ChromeIconId.more,
            label: strings.moreOptions,
            press: press,
            anchor: _$dots,
            onTap: (button) => _menu(button.globalRect),
          ),
          ConfirmBoxItemButton.edit => _ItemButton(
            key: ValueKey('confirm-box-edit-${item.id}'),
            icon: ChromeIconId.edit,
            label: strings.editItem,
            press: press,
            onTap: (_) => _edit(),
          ),
          ConfirmBoxItemButton.spoiler => _ItemButton(
            key: ValueKey('confirm-box-spoiler-${item.id}'),
            icon: ChromeIconId.hide,
            label: item.spoiler
                ? strings.disableSpoiler
                : strings.enableSpoiler,
            press: press,
            onTap: (_) => _toggleSpoiler(),
          ),
          ConfirmBoxItemButton.delete => _ItemButton(
            key: ValueKey('confirm-box-delete-${item.id}'),
            icon: isPill ? ChromeIconId.close : ChromeIconId.delete,
            label: strings.deleteItem,
            press: press,
            onTap: (_) => _delete(),
          ),
        },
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
        child: ConfirmBoxLiftFade(
          album: widget.album,
          child: _Pill(
            buttons: buttons,
            style: style,
            color: colors.pill,
            axis: axis,
            reaches: reaches,
          ),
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
        cursor: widget.isHeld
            ? box.style.group.heldCursor
            : edits
            ? SystemMouseCursors.click
            : MouseCursor.defer,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        // A click on a picture shows no press, the cursor alone tells of it.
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
                _Reach(
                  margin: reachOf(index).resolve(Directionality.of(context)),
                  child: SizedBox.fromSize(size: button, child: child),
                )
              else
                SizedBox.fromSize(size: button, child: child),
          ],
        ),
      ],
    );
  }
}

/// [child] with a [margin] that is pressed as its middle is, so a button shows
/// its own press wherever the finger lands around it.
class _Reach extends SingleChildRenderObjectWidget {
  const _Reach({required this.margin, required super.child});

  final EdgeInsets margin;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderReach(margin);

  @override
  void updateRenderObject(BuildContext context, _RenderReach renderObject) =>
      renderObject.padding = margin;
}

final class _RenderReach extends RenderPadding {
  _RenderReach(EdgeInsets margin) : super(padding: margin);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    final child = this.child;
    if (child == null || !size.contains(position)) return false;
    final middle = child.size.center(Offset.zero);
    return result.addWithRawTransform(
      transform: MatrixUtils.forceToPoint(middle),
      position: middle,
      hitTest: (result, _) => child.hitTest(result, position: middle),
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
  final ChromeIconId icon;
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
          child: Center(child: ChromeIcon(icon)),
        ),
      ),
    ),
  );
}
