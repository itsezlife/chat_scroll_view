import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/widgets/cap_hit_shake.dart';
import 'package:chat_scroll_view_example/src/common/widgets/frozen_value.dart';
import 'package:chat_scroll_view_example/src/common/widgets/selection_cap_haptic.dart';
import 'package:chat_scroll_view_example/src/features/chat/save/chat_save_entries.dart';
import 'package:flutter/material.dart';

/// Toolbar body height below the top [SafeArea] inset.
const double kSelectionAppBarHeight = 52;

/// Contextual top bar shown while selection mode is active.
///
/// Slides down from above the viewport with a close button and a live count
/// of selected messages. Meant to be overlaid (e.g. inside a [Stack]) so the
/// chat itself never resizes — when idle it collapses to nothing.
///
/// When [topInset] is set, it is driven every animation frame with
/// `curveProgress × (top safe padding + [kSelectionAppBarHeight])` so an
/// overlaid [ChatScrollView] can keep its floating header in sync with the
/// slide without waiting on layout.
class SelectionAppBar extends StatefulWidget {
  /// Slides in above the chat while [selection] mode is active.
  const SelectionAppBar({
    required this.selection,
    this.topInset,
    this.onCopy,
    this.canCopy,
    this.onSelectText,
    this.onEdit,
    this.canEdit,
    this.onDelete,
    this.saveEntryOf,
    this.onSave,
    super.key,
  });

  /// Selection state — drives visibility and the count.
  final ChatSelectionController selection;

  /// Optional viewport top inset to animate in lockstep with the slide.
  final ValueNotifier<double>? topInset;

  /// Copy selected messages.
  final VoidCallback? onCopy;

  /// Whether the message with the given id may be copied, or null for every
  /// message. The Copy button is not shown while a selected message may not
  /// be (protection); the selection itself stays. The bar rebuilds when the
  /// selection notifies, which a host whose answers change makes it do
  /// (`ChatSelectionController.reapplyCanCopy`).
  final bool Function(int messageId)? canCopy;

  /// Enter character-range text selection for the single selected message.
  ///
  /// Shown only while [selection] count is exactly one. Hosts wire this to
  /// the markdown bridge (`enterTextSelection`) when that path is available.
  final VoidCallback? onSelectText;

  /// Edit the single selected message.
  final VoidCallback? onEdit;

  /// Whether the message with the given id may be edited, or null for every
  /// message. The Edit button is not shown while the one selected message may
  /// not be (a sticker has no text to change).
  final bool Function(int messageId)? canEdit;

  /// Delete selected messages.
  final VoidCallback? onDelete;

  /// The save entry over the selected messages, or null for none: read
  /// each time the selection notifies, never from a build (the answer can
  /// report what it offers), so an entry protection takes away goes as soon
  /// as the selection notifies (`ChatSelectionController.reapplyCanCopy`).
  final ChatSaveEntry? Function(Iterable<int> messageIds)? saveEntryOf;

  /// Saves the selected messages' media with the entry [saveEntryOf] gave.
  final ValueChanged<ChatSaveEntry>? onSave;

  @override
  State<SelectionAppBar> createState() => _SelectionAppBarState();
}

class _SelectionAppBarState extends State<SelectionAppBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t;
  late final CurvedAnimation _slideCurve;
  late final Animation<Offset> _slide;
  bool _mode = false;

  // The save entry over the selection, read when it notifies.
  ChatSaveEntry? _$saveEntry;

  @override
  void initState() {
    super.initState();
    _mode = widget.selection.isSelectionMode;
    _t = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: _mode ? 1.0 : 0.0,
    );
    _slideCurve = CurvedAnimation(parent: _t, curve: Curves.easeOutCubic);
    _slide = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(_slideCurve);
    _t.addListener(_onTick);
    widget.selection.addListener(_onSelectionChanged);
    _readSaveEntry();
  }

  @override
  void didUpdateWidget(SelectionAppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.selection, widget.selection)) {
      oldWidget.selection.removeListener(_onSelectionChanged);
      widget.selection.addListener(_onSelectionChanged);
      _onSelectionChanged();
    } else if (oldWidget.saveEntryOf != widget.saveEntryOf) {
      _readSaveEntry();
    }
    if (!identical(oldWidget.topInset, widget.topInset)) {
      _publishTopInset();
    }
  }

  @override
  void dispose() {
    _t.removeListener(_onTick);
    widget.selection.removeListener(_onSelectionChanged);
    widget.topInset?.value = 0;
    _slideCurve.dispose();
    _t.dispose();
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    _publishTopInset();
  }

  void _publishTopInset() {
    final inset = widget.topInset;
    if (inset == null) return;
    final next = _t.isDismissed
        ? 0.0
        : _slideCurve.value * kSelectionAppBarHeight;
    if (inset.value != next) inset.value = next;
  }

  void _onSelectionChanged() {
    // Guard the entire callback: the selection controller's listener list is
    // owned by the controller, not the State, so a late notification (e.g.
    // controller outlives the route) can otherwise reach `_t.forward()`
    // after `_t.dispose()` ran.
    if (!mounted) return;
    final mode = widget.selection.isSelectionMode;
    if (mode != _mode) {
      _mode = mode;
      if (mode) {
        _t.forward();
      } else {
        _t.reverse();
      }
    }
    // Rebuild for the live count even when the mode itself did not change.
    setState(_readSaveEntry);
  }

  // None while the bar slides out: the count is frozen, the selection gone.
  void _readSaveEntry() => _$saveEntry = switch (widget.saveEntryOf) {
    final entryOf? when _mode => entryOf(widget.selection.selectedIds),
    _ => null,
  };

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    builder: (context, _) {
      if (_t.isDismissed) return const SizedBox.shrink();
      final scheme = Theme.of(context).colorScheme;
      return ClipRect(
        child: SlideTransition(
          position: _slide,
          child: IgnorePointer(
            ignoring: _t.value < 0.5,
            child: FrozenValue<int>(
              frozen: !_mode,
              value: widget.selection.count,
              builder: (context, count) => _bar(scheme, count),
            ),
          ),
        ),
      );
    },
  );

  // Only a lone selected message can be refused: the button of a selection of
  // several was never an edit of any one of them.
  bool _mayEdit(int count) {
    final canEdit = widget.canEdit;
    if (canEdit == null || count != 1) return true;
    // The count is frozen while the bar slides out, after the selection
    // emptied: there is no message to refuse then, and the button leaves with
    // the bar as it was.
    final id = widget.selection.selectedIds.firstOrNull;
    return id == null || canEdit(id);
  }

  bool get _mayCopy => switch (widget.canCopy) {
    final canCopy? => widget.selection.selectedIds.every(canCopy),
    null => true,
  };

  Widget _bar(ColorScheme scheme, int count) => DecoratedBox(
    decoration: BoxDecoration(
      color: scheme.surfaceContainerHigh,
      border: Border(
        bottom: BorderSide(color: scheme.outlineVariant, width: 0.5),
      ),
    ),
    child: SafeArea(
      bottom: false,
      child: SizedBox(
        height: kSelectionAppBarHeight,
        child: Row(
          children: <Widget>[
            IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: 'Отменить выделение',
              color: scheme.onSurface,
              onPressed: widget.selection.clear,
            ),
            CapHitShake(
              hits: widget.selection.capHits,
              onHit: playSelectionCapHaptic,
              child: Text(
                'Выбрано: $count',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Spacer(),
            if (widget.onSelectText != null && count == 1)
              IconButton(
                icon: const Icon(Icons.text_fields_rounded),
                tooltip: 'Выделить текст',
                color: scheme.onSurface,
                onPressed: widget.onSelectText,
              ),
            if (widget.onCopy != null && _mayCopy)
              IconButton(
                icon: const Icon(Icons.copy_rounded),
                tooltip: 'Копировать',
                color: scheme.onSurface,
                onPressed: widget.onCopy,
              ),
            if ((widget.onSave, _$saveEntry) case (final onSave?, final entry?))
              IconButton(
                icon: const Icon(Icons.download_outlined),
                tooltip: entry.label,
                color: scheme.onSurface,
                onPressed: () => onSave(entry),
              ),
            if (widget.onEdit != null && _mayEdit(count))
              IconButton(
                icon: const Icon(Icons.edit_rounded),
                tooltip: 'Изменить',
                color: scheme.onSurface,
                onPressed: widget.onEdit,
              ),
            if (widget.onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                tooltip: 'Удалить',
                color: scheme.onSurface,
                onPressed: widget.onDelete,
              ),
          ],
        ),
      ),
    ),
  );
}
