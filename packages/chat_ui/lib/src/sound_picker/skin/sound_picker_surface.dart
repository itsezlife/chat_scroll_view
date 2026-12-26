import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/src/sound_picker/skin/sound_picker_appear.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_colors.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_fold.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_footer.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_header.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_mark.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_row.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_sections.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_selection_header.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_specs.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_style.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_swipe.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_volume.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_actions.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_controller.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';

/// A sound picker on a page, a sheet or a box.
///
/// It draws a [SoundPickerController] and hands it what the user does; what
/// is saved, what is heard and what a file must be are the controller's.
/// `SoundPickerPresenter` opens it.
class SoundPickerSurface extends StatefulWidget {
  /// The surface of [picker] in [style] on [form].
  const SoundPickerSurface({
    required this.picker,
    required this.actions,
    required this.style,
    required this.form,
    required this.onLeave,
    this.slots = const SoundPickerSlots(),
    this.title,
    this.subtitle,
    this.picture,
    super.key,
  });

  /// Key of the row that chooses [sound].
  static ValueKey<String> rowKey(NoticeSound sound) => ValueKey(
    'sound-picker-${switch (sound) {
      NoticeSound$Standard() => 'standard',
      NoticeSound$None() => 'none',
      NoticeSound$Tone(:final id) => 'tone-$id',
    }}',
  );

  /// Key of the row that adds a tone.
  static const ValueKey<String> uploadKey = ValueKey('sound-picker-upload');

  /// The choice.
  final SoundPickerController picker;

  /// What else can be done.
  final SoundPickerActions actions;

  /// How it looks.
  final SoundPickerStyle style;

  /// What it stands on.
  final SoundPickerForm form;

  /// Takes the surface away; called once.
  final VoidCallback onLeave;

  /// The parts the host draws.
  final SoundPickerSlots slots;

  /// Over the list; null for the strings' own.
  final String? title;

  /// Under the title, such as what is chosen where the title says of whom.
  final String? subtitle;

  /// At the end of the bar: a picture of whose sound this is, or null.
  final WidgetBuilder? picture;

  @override
  State<SoundPickerSurface> createState() => _SoundPickerSurfaceState();
}

class _SoundPickerSurfaceState extends State<SoundPickerSurface> {
  bool _isLeft = false;

  void _leave({required bool isSaved}) {
    if (_isLeft) return;
    _isLeft = true;
    if (isSaved) widget.picker.confirm();
    widget.onLeave();
  }

  SoundPickerActions get _actions => widget.actions;

  Future<bool> _ask(List<NoticeTone> tones) async {
    if (!mounted) return false;
    final strings = ChromeStringsScope.soundPickerOf(context);
    final isMeant = await ChromeAlert.show(
      context,
      title: strings.deleteTitle(tones.length),
      message: strings.deleteText(tones.length == 1 ? tones.first.title : null),
      confirm: strings.delete,
      cancel: strings.cancel,
    );
    return isMeant ?? false;
  }

  void _delete(Iterable<NoticeToneId> ids) => unawaited(
    _actions.delete(ids, ask: widget.style.asksToDelete ? _ask : null),
  );

  void _hold(NoticeToneId id) {
    if (_actions.isSelecting) return;
    if (_actions.toggle(id)) ChromeCues.play(ChromeMoment.rowHeld);
  }

  // The row pulled aside from its action.
  final ValueNotifier<Object?> _pulledAside = ValueNotifier(null);

  // The tones the list had, null until it came; and those that came later and
  // have not shown yet.
  Set<NoticeToneId>? _known;
  final Set<NoticeToneId> _fresh = {};

  void _onPicker() {
    final state = widget.picker.value;
    final known = _known;
    if (known == null && state is SoundPickerState$Loading) return;
    final now = {for (final tone in state.tones) tone.id};
    if (known != null) _fresh.addAll(now.difference(known));
    _known = now;
  }

  @override
  void initState() {
    super.initState();
    widget.picker.addListener(_onPicker);
    _onPicker();
  }

  @override
  void didUpdateWidget(SoundPickerSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.picker, widget.picker)) return;
    oldWidget.picker.removeListener(_onPicker);
    widget.picker.addListener(_onPicker);
    _known = null;
    _fresh.clear();
    _onPicker();
  }

  @override
  void dispose() {
    widget.picker.removeListener(_onPicker);
    _pulledAside.dispose();
    super.dispose();
  }

  ChromeMenuHandle? _menu;

  void _openMenu(BuildContext context, NoticeToneId id, Offset at) {
    if (_menu?.isOpen ?? false) return;
    _menu = ChromeMenu.show(
      context,
      anchor: at & Size.zero,
      look: const ChromeMenuLook.classic(),
      entries: [
        ChromeMenuEntry.action(
          id: 'delete',
          label: ChromeStringsScope.soundPickerOf(context).delete,
          icon: const ChromeIcon(ChromeIconId.delete),
          destructive: true,
          onSelected: () => _delete([id]),
        ),
      ],
    );
  }

  SoundPickerView _viewOf(SoundPickerColors colors) => SoundPickerView(
    picker: widget.picker,
    actions: widget.actions,
    state: widget.picker.value,
    style: widget.style,
    colors: colors,
    form: widget.form,
    leave: _leave,
  );

  @override
  Widget build(BuildContext context) {
    final colors = widget.style.colors(ChromeThemeScope.paletteOf(context));
    return ListenableBuilder(
      listenable: Listenable.merge([widget.picker, widget.actions]),
      builder: (context, _) {
        final view = _viewOf(colors);
        return PopScope(
          canPop: !_actions.isSelecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _actions.clearSelection();
          },
          child: switch (widget.form) {
            SoundPickerForm.page => _page(context, view),
            SoundPickerForm.sheet => _sheet(context, view),
            SoundPickerForm.box => _box(context, view),
          },
        );
      },
    );
  }

  Widget _page(BuildContext context, SoundPickerView view) => ColoredBox(
    color: view.colors.ground,
    child: Column(
      children: [
        SizedBox(height: MediaQuery.paddingOf(context).top),
        _header(context, view),
        Expanded(child: _list(context, view)),
        ?_footer(context, view),
      ],
    ),
  );

  Widget _sheet(BuildContext context, SoundPickerView view) {
    final spec = view.style.surface;
    return ChromeSheet.builder(
      color: view.colors.ground,
      radius: spec.sheetRadius,
      maxWidth: spec.sheetMaxWidth,
      header: _header(context, view),
      builder: (context, physics) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: _list(
              context,
              view,
              physics: physics,
              shrinks: !spec.fillsSheet,
            ),
          ),
          ?_footer(context, view),
        ],
      ),
    );
  }

  Widget _box(BuildContext context, SoundPickerView view) {
    final spec = view.style.surface;
    return ChromeBox(
      width: spec.boxWidth,
      maxHeight: spec.boxMaxHeight,
      child: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        removeBottom: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _header(context, view),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: spec.listMaxHeight),
                child: _list(context, view, shrinks: true),
              ),
            ),
            ?_footer(context, view),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, SoundPickerView view) {
    final stock = SoundPickerHeader(
      view: view,
      title: widget.title ?? ChromeStringsScope.soundPickerOf(context).title,
      subtitle: widget.subtitle,
      picture: widget.picture,
    );
    final bar = widget.slots.header?.call(context, view, stock) ?? stock;
    if (view.style.delete != SoundPickerDelete.hold) return bar;
    return AnimatedSwitcher(
      duration: ChromeMotionScope.of(
        context,
      ).speed.scale(view.style.header.swap),
      child: _actions.isSelecting
          ? KeyedSubtree(
              key: const ValueKey('sound-picker-selection'),
              child: _selectionHeader(context, view),
            )
          : bar,
    );
  }

  Widget _selectionHeader(BuildContext context, SoundPickerView view) {
    final stock = SoundPickerSelectionHeader(
      view: view,
      onDelete: () => _delete([for (final tone in _actions.selected) tone.id]),
    );
    return widget.slots.selectionHeader?.call(context, view, stock) ?? stock;
  }

  Widget? _footer(BuildContext context, SoundPickerView view) {
    final spec = view.style.footer;
    if (spec == null) return null;
    final stock = SoundPickerFooter(view: view, spec: spec);
    final part = widget.slots.footer?.call(context, view, stock) ?? stock;
    return view.form == SoundPickerForm.box
        ? part
        : SafeArea(top: false, child: part);
  }

  Widget _list(
    BuildContext context,
    SoundPickerView view, {
    ScrollPhysics? physics,
    bool shrinks = false,
  }) {
    final style = view.style;
    final sections = SoundPickerSection.of(
      style.sections,
      view.state,
      canUpload: view.actions.canUpload,
      hasVolume: view.picker.policy.offersVolume,
    );
    final parts = [
      for (final (index, section) in sections.indexed)
        ..._partsOf(context, view, section, isFirst: index == 0),
    ];
    final bottom = style.footer == null
        ? MediaQuery.paddingOf(context).bottom
        : 0.0;
    final list = ListView.builder(
      physics: physics,
      shrinkWrap: shrinks,
      padding: EdgeInsets.only(
        top: style.card.topGap,
        bottom: style.card.bottomGap + bottom,
      ),
      itemCount: parts.length,
      itemBuilder: (context, index) => parts[index],
    );
    if (style.delete != SoundPickerDelete.swipe) return list;
    return NotificationListener<ScrollStartNotification>(
      onNotification: (_) {
        _pulledAside.value = null;
        return false;
      },
      child: list,
    );
  }

  Iterable<Widget> _partsOf(
    BuildContext context,
    SoundPickerView view,
    SoundPickerSection section, {
    required bool isFirst,
  }) {
    final card = view.style.card;
    final title = _title(context, view, section);
    final isOnCard = title != null && view.style.title.isOnCard;
    Widget onCard(Widget child, {required bool isTop, required bool isBottom}) {
      final radius = Radius.circular(card.radius);
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: card.inset),
        child: ClipRRect(
          clipBehavior: card.radius > 0 && (isTop || isBottom)
              ? Clip.antiAlias
              : Clip.none,
          borderRadius: BorderRadius.vertical(
            top: isTop ? radius : Radius.zero,
            bottom: isBottom ? radius : Radius.zero,
          ),
          child: ColoredBox(color: view.colors.card, child: child),
        ),
      );
    }

    final last = section.rows.length - 1;
    final folds = section.rows.contains(const SoundPickerRow.volume());
    Widget folding(Widget part) => folds
        ? SoundPickerFold(
            isOpen: view.state.hasVolume,
            duration: view.style.volume.fold,
            child: part,
          )
        : part;
    return [
      if (!isFirst && card.gap > 0) folding(SizedBox(height: card.gap)),
      if (title != null)
        folding(
          isOnCard
              ? onCard(title, isTop: true, isBottom: false)
              : Padding(
                  padding: EdgeInsets.symmetric(horizontal: card.inset),
                  child: title,
                ),
        ),
      for (final (index, row) in section.rows.indexed)
        folding(
          onCard(
            _divided(view, _row(context, view, row), isLast: index == last),
            isTop: index == 0 && !isOnCard,
            isBottom: index == last,
          ),
        ),
      ?_note(context, view, section),
    ];
  }

  Widget _divided(SoundPickerView view, Widget row, {required bool isLast}) {
    final spec = view.style.row;
    if (isLast || spec.divider == 0) return row;
    return Stack(
      children: [
        row,
        PositionedDirectional(
          start: spec.dividerStart,
          end: spec.dividerEnd,
          bottom: 0,
          height: spec.divider,
          child: ColoredBox(color: view.colors.divider),
        ),
      ],
    );
  }

  Widget? _title(
    BuildContext context,
    SoundPickerView view,
    SoundPickerSection section,
  ) {
    final kind = section.spec.title;
    if (kind == null) return null;
    final strings = ChromeStringsScope.soundPickerOf(context);
    final spec = view.style.title;
    final words = switch (kind) {
      SoundPickerTitleKind.choose => strings.choose,
      SoundPickerTitleKind.own => strings.ownTones,
      SoundPickerTitleKind.app => strings.appTones,
      SoundPickerTitleKind.system => strings.systemTones,
      SoundPickerTitleKind.volume => strings.volume,
    };
    final stock = ConstrainedBox(
      constraints: BoxConstraints(minHeight: spec.minHeight),
      child: Padding(
        padding: spec.padding,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: Semantics(
            header: true,
            child: Text(
              spec.isUpperCase ? words.toUpperCase() : words,
              style: ChromeTypography.of(context).copyWith(
                fontSize: spec.size,
                fontWeight: spec.weight,
                color: view.colors.sectionTitle,
              ),
            ),
          ),
        ),
      ),
    );
    return widget.slots.title?.call(context, view, section, stock) ?? stock;
  }

  Widget? _note(
    BuildContext context,
    SoundPickerView view,
    SoundPickerSection section,
  ) {
    final kind = section.spec.note;
    if (kind == null || !view.picker.canAdd) return null;
    final strings = ChromeStringsScope.soundPickerOf(context);
    final spec = view.style.note;
    final words = Padding(
      padding: spec.padding,
      child: Text(
        switch (kind) {
          SoundPickerNoteKind.hold => strings.uploadHint,
          SoundPickerNoteKind.click => strings.saveHint,
        },
        style: ChromeTypography.of(
          context,
        ).copyWith(fontSize: spec.size, color: view.colors.second),
      ),
    );
    final stock = spec.isBand
        ? ColoredBox(
            color: view.colors.band,
            child: SizedBox(width: double.infinity, child: words),
          )
        : Padding(
            padding: EdgeInsets.symmetric(horizontal: view.style.card.inset),
            child: words,
          );
    return widget.slots.note?.call(context, view, section, stock) ?? stock;
  }

  Widget _row(BuildContext context, SoundPickerView view, SoundPickerRow row) {
    final stock = switch (row) {
      final SoundPickerRow$Choice row => _choice(context, view, row),
      SoundPickerRow$Upload() => _upload(context, view),
      SoundPickerRow$Volume() => SoundPickerVolume(view: view),
      SoundPickerRow$Failed() => _failed(context, view),
    };
    return widget.slots.row?.call(context, view, row, stock) ?? stock;
  }

  Widget _choice(
    BuildContext context,
    SoundPickerView view,
    SoundPickerRow$Choice row,
  ) {
    final strings = ChromeStringsScope.soundPickerOf(context);
    final spec = view.style.mark;
    final delete = view.style.delete;
    final id = row.isOwn ? row.tone!.id : null;
    final isSelecting = _actions.isSelecting;
    final isChosen = view.state.isChosen(row.sound);
    final isSelected = _actions.selected.any((tone) => tone.id == id);
    final mark = isSelecting && id != null
        ? SoundPickerSelectionMark(
            size: spec.size,
            colors: view.colors,
            isSelected: isSelected,
          )
        : SoundPickerMark(spec: spec, colors: view.colors, isChosen: isChosen);
    final tile = SoundPickerTile(
      view: view,
      words: switch (row.sound) {
        NoticeSound$Standard() => strings.standard,
        NoticeSound$None() => strings.none,
        NoticeSound$Tone(:final id) => row.tone?.title ?? id,
      },
      leading: widget.slots.mark?.call(context, view, row, mark) ?? mark,
      leadingCenter: spec.center,
      onTap: !isSelecting
          ? () => view.picker.choose(row.sound)
          : id != null
          ? () => _actions.toggle(id)
          : null,
    );
    final choice = MergeSemantics(
      key: SoundPickerSurface.rowKey(row.sound),
      child: Semantics(
        checked: isSelecting ? isSelected : isChosen,
        inMutuallyExclusiveGroup: !isSelecting,
        customSemanticsActions: {
          if (id != null && delete != SoundPickerDelete.none)
            CustomSemanticsAction(label: strings.delete): () => _delete([id]),
        },
        child: id == null
            ? tile
            : switch (delete) {
                SoundPickerDelete.none => tile,
                SoundPickerDelete.swipe => SoundPickerSwipe(
                  id: id,
                  open: _pulledAside,
                  spec: view.style.swipe,
                  colors: view.colors,
                  label: strings.delete,
                  onAction: () => _delete([id]),
                  child: tile,
                ),
                SoundPickerDelete.hold => GestureDetector(
                  onLongPress: () => _hold(id),
                  excludeFromSemantics: true,
                  child: tile,
                ),
                SoundPickerDelete.menu => GestureDetector(
                  onSecondaryTapUp: (details) =>
                      _openMenu(context, id, details.globalPosition),
                  excludeFromSemantics: true,
                  child: tile,
                ),
              },
      ),
    );
    final tone = row.tone?.id;
    if (!_fresh.contains(tone)) return choice;
    return SoundPickerAppear(
      key: ValueKey(tone),
      duration: view.style.row.appear,
      onEnd: () => _fresh.remove(tone),
      child: choice,
    );
  }

  Widget _upload(BuildContext context, SoundPickerView view) {
    final spec = view.style.upload;
    final colors = view.colors;
    final isPlain = spec.plate == 0;
    final isBusy = view.actions.isUploading;
    final glyph = ChromeIcon(
      ChromeIconId.add,
      size: spec.glyph,
      color: isPlain ? colors.accent : colors.onAccent,
    );
    return SoundPickerTile(
      key: SoundPickerSurface.uploadKey,
      view: view,
      words: ChromeStringsScope.soundPickerOf(context).upload,
      color: colors.accent,
      leading: isBusy
          ? ChromeSpinner(
              extent: math.max(spec.plate, spec.glyph),
              strokeWidth: 2,
              inset: 1,
            )
          : isPlain
          ? glyph
          : DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accent,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: spec.plate,
                child: Center(child: glyph),
              ),
            ),
      leadingCenter: spec.center,
      onTap: isBusy ? null : view.actions.upload,
    );
  }

  Widget _failed(BuildContext context, SoundPickerView view) {
    final strings = ChromeStringsScope.soundPickerOf(context);
    final colors = view.colors;
    return SoundPickerTile(
      view: view,
      words: strings.listFailed,
      color: colors.second,
      leading: ChromeIcon(
        ChromeIconId.retry,
        size: math.min(view.style.mark.size, 20),
        color: colors.second,
      ),
      leadingCenter: view.style.mark.center,
      detail: Text(
        strings.retryList,
        style: ChromeTypography.of(
          context,
        ).copyWith(fontSize: view.style.row.textSize, color: colors.accent),
      ),
      onTap: view.picker.load,
    );
  }
}
