import 'dart:async';

import 'package:chat_ui/src/chat_list/chat_avatar.dart';
import 'package:chat_ui/src/chat_list/chat_list_cell_style.dart';
import 'package:chat_ui/src/chat_list/chat_list_controller.dart';
import 'package:chat_ui/src/chat_list/chat_list_date.dart';
import 'package:chat_ui/src/chat_list/chat_list_motion.dart';
import 'package:chat_ui/src/chat_list/chat_list_open_guard.dart';
import 'package:chat_ui/src/chat_list/chat_list_row.dart';
import 'package:chat_ui/src/chat_list/chat_list_row_cell.dart';
import 'package:chat_ui/src/chat_list/chat_list_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// Builds one chat's row: [cell] is the row the list would show, [onTap]
/// opens the chat through the list's guard. A host wraps [cell] (a pick's
/// check, a swipe) or returns its own; a row's height is the list's.
typedef ChatListCellBuilder =
    Widget Function(
      BuildContext context,
      ChatListRow row,
      VoidCallback onTap,
      Widget cell,
    );

/// The host's delivery mark of [summary]'s top message (a send on its way,
/// one that failed), or null to read it from the summary.
typedef ChatDeliveryOf = ChatDeliveryMark? Function(ChatSummary summary);

/// The chat list's skin over a [ChatListController]: the folder's chats in
/// order, the archive row above them in the main folder, the next page
/// asked as the end comes near, and a retry row when a page failed.
///
/// Rows move as the order changes ([ChatListMotion]: a row slides to its
/// new place, removed rows stay under the ones sliding over them); a folder
/// switch shows the new folder at once. Every row has the same height, the
/// cell style's under the ambient text scale.
///
/// Taps open one chat at a time ([ChatListOpenGuard]): [onOpen] answering
/// the pushed route's future keeps the other rows from opening until it
/// completes.
///
/// Wants a `ChromeThemeScope` (chat list tokens), a `ChromeStringsScope`
/// (chat list strings) and a `ChromeTextRoot` above it.
class ChatListView extends StatefulWidget {
  /// The list of [controller]'s chats, opening one with [onOpen].
  const ChatListView({
    required this.controller,
    required this.onOpen,
    this.onOpenArchive,
    this.style = ChatListCellStyle.$Android,
    this.cellBuilder,
    this.avatarBuilder,
    this.deliveryOf,
    this.dateText = ChatListDateForm.text,
    this.now = DateTime.now,
    this.emptyBuilder,
    this.scrollController,
    this.loadAhead = 10,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  /// The chats shown.
  final ChatListController controller;

  /// Opens a chat; a future keeps the rows guarded until it completes.
  final FutureOr<void> Function(ChatSummary chat) onOpen;

  /// Opens the archive; null hides the archive row.
  final FutureOr<void> Function()? onOpenArchive;

  /// The rows' look.
  final ChatListCellStyle style;

  /// The host's row over the default one.
  final ChatListCellBuilder? cellBuilder;

  /// The host's pictures over the placeholders.
  final ChatAvatarBuilder? avatarBuilder;

  /// The host's delivery marks.
  final ChatDeliveryOf? deliveryOf;

  /// How a row's date reads.
  final ChatListDateText dateText;

  /// The present, for the dates.
  final DateTime Function() now;

  /// What shows when the folder has no chat once the list was read; null
  /// for nothing.
  final WidgetBuilder? emptyBuilder;

  /// The list's scroll controller.
  final ScrollController? scrollController;

  /// How many rows before the end the next page is asked.
  final int loadAhead;

  /// Room kept around the rows inside the scroll view: a host's glass
  /// header and the safe insets, which the rows scroll under.
  final EdgeInsets padding;

  @override
  State<ChatListView> createState() => _ChatListViewState();
}

// The archive row's key: no chat id can equal it.
const Object _archiveKey = _ArchiveRowKey();

final class _ArchiveRowKey {
  const _ArchiveRowKey();
}

class _ChatListViewState extends State<ChatListView>
    with SingleTickerProviderStateMixin {
  final ChatListOpenGuard _guard = ChatListOpenGuard();
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: ChatListMotion.duration,
    value: 1,
  )..addStatusListener(_onProgressStatus);
  late final ChatListMotion<Object> _motion;
  late List<Object> _keys;
  late Map<Object, Object> _items;
  late ChatFolder _folder;

  ChatListStateEntity get _data => widget.controller.state.data;

  @override
  void initState() {
    super.initState();
    _take(_data);
    _motion = ChatListMotion(keys: _keys);
    widget.controller.addListener(_onState);
  }

  @override
  void didUpdateWidget(ChatListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onState);
      widget.controller.addListener(_onState);
      _take(_data);
      _motion.reset(_keys);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _progress.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(ChatListMotion.duration);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onState);
    _progress.dispose();
    super.dispose();
  }

  bool _showsArchive(ChatListStateEntity data) =>
      widget.onOpenArchive != null && data.showsArchive;

  // The rows' keys and items: the archive row first when it shows.
  void _take(ChatListStateEntity data) {
    _folder = data.folder;
    _keys = [
      if (_showsArchive(data)) _archiveKey,
      for (final chat in data.chats) chat.chat,
    ];
    _items = {
      if (_showsArchive(data)) _archiveKey: data.archived,
      for (final chat in data.chats) chat.chat: chat,
    };
  }

  void _onState() {
    final data = _data;
    final oldItems = _items;
    final folderChanged = data.folder != _folder;
    final t = ChatListMotion.curve.transform(_progress.value);
    _take(data);
    if (folderChanged) {
      _progress.value = 1;
      _motion.reset(_keys);
    } else if (_motion.change(_keys, t, itemOf: (key) => oldItems[key]!)) {
      _progress.forward(from: 0);
    }
    setState(() {});
  }

  void _onProgressStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !_motion.moving) return;
    setState(_motion.settle);
  }

  void _open(ChatSummary chat) => _guard.run(() => widget.onOpen(chat));

  void _openArchive() {
    if (widget.onOpenArchive case final open?) _guard.run(open);
  }

  void _askMore(int index, int count) {
    final state = widget.controller.state;
    if (index < count - widget.loadAhead || !state.canLoadMore) return;
    if (state.isFailed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final now = widget.controller.state;
      if (now.canLoadMore && !now.isFailed) widget.controller.loadMore();
    });
  }

  Widget _rowOf(
    BuildContext context,
    Object item,
    DateTime now,
    ChatListLineGrowth growth,
  ) {
    switch (item) {
      case final ChatSummary chat:
        final row = ChatListRow.of(
          chat,
          delivery: widget.deliveryOf?.call(chat),
          drafts: widget.style.drafts,
        );
        void onTap() => _open(chat);
        final cell = ChatListRowCell(
          row: row,
          now: now,
          style: widget.style,
          growth: growth,
          dateText: widget.dateText,
          avatarBuilder: widget.avatarBuilder,
          onTap: onTap,
        );
        return switch (widget.cellBuilder) {
          final build? => build(context, row, onTap, cell),
          null => cell,
        };
      case final List<ChatSummary> archived:
        return ChatListArchiveCell(
          chats: archived,
          now: now,
          style: widget.style,
          growth: growth,
          dateText: widget.dateText,
          onTap: _openArchive,
        );
      default:
        throw StateError('A chat list row of ${item.runtimeType}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final data = state.data;
    final tokens = ChromeThemeScope.chatListOf(context);
    final growth = widget.style.growthFor(
      MediaQuery.textScalerOf(context),
      ChromeTypography.of(context),
    );
    final extent = widget.style.extentWith(growth);
    final now = widget.now();
    if (data.loaded && _keys.isEmpty && !_motion.moving && !state.isFailed) {
      if (widget.emptyBuilder case final empty?) {
        return ColoredBox(color: tokens.background, child: empty(context));
      }
    }
    return ColoredBox(
      color: tokens.background,
      child: AnimatedBuilder(
        animation: _progress,
        builder: (context, _) {
          final t = ChatListMotion.curve.transform(_progress.value);
          final slots = _motion.slotsFor(_keys.length);
          return CustomScrollView(
            controller: widget.scrollController,
            slivers: [
              SliverPadding(
                padding: widget.padding.copyWith(bottom: 0),
                sliver: SliverFixedExtentList(
                  itemExtent: extent,
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      _askMore(index, _keys.length);
                      final ghosts = _motion.ghostsAt(index);
                      final key = index < _keys.length ? _keys[index] : null;
                      return Stack(
                        key: switch (key) {
                          final key? => ValueKey<Object>(key),
                          null => null,
                        },
                        clipBehavior: Clip.none,
                        children: [
                          for (final ghost in ghosts)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: (ghost.slot - index) * extent,
                              height: extent,
                              child: IgnorePointer(
                                child: ExcludeSemantics(
                                  child: _rowOf(
                                    context,
                                    ghost.item,
                                    now,
                                    growth,
                                  ),
                                ),
                              ),
                            ),
                          if (key != null)
                            Positioned.fill(
                              child: Transform.translate(
                                offset: Offset(
                                  0,
                                  _motion.offsetOf(key, t) * extent,
                                ),
                                child: Opacity(
                                  opacity: _motion.opacityOf(key, t),
                                  child: _rowOf(
                                    context,
                                    _items[key]!,
                                    now,
                                    growth,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                    childCount: slots,
                    findChildIndexCallback: (key) => switch (key) {
                      ValueKey<Object>(:final value) => _indexOf(value),
                      _ => null,
                    },
                  ),
                ),
              ),
              if (state.isFailed && data.loaded)
                SliverToBoxAdapter(
                  child: _RetryRow(onRetry: widget.controller.loadMore),
                ),
              SliverToBoxAdapter(
                child: SizedBox(height: widget.padding.bottom),
              ),
            ],
          );
        },
      ),
    );
  }

  int? _indexOf(Object key) {
    final index = _keys.indexOf(key);
    return index < 0 ? null : index;
  }
}

// The row at the end of a list whose page failed: the words and the retry.
class _RetryRow extends StatelessWidget {
  const _RetryRow({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context);
    final tokens = ChromeThemeScope.chatListOf(context);
    final base = ChromeTypography.of(context);
    return Semantics(
      button: true,
      label: '${strings.loadMoreFailed}, ${strings.retry}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onRetry,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${strings.loadMoreFailed}. '),
                TextSpan(
                  text: strings.retry,
                  style: TextStyle(
                    color: tokens.dateCounted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: base.copyWith(fontSize: 14, color: tokens.preview),
          ),
        ),
      ),
    );
  }
}
