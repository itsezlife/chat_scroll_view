import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatDeliveryMark,
        ChatListActionPolicy,
        ChatListController,
        ChatListDataSource,
        ChatListMotion,
        ChatListPaging,
        ChatListPaging$Failed,
        ChatListRow,
        ChatListTapOutcome;
import 'package:chat_ui/src/chat_list/chat_avatar.dart';
import 'package:chat_ui/src/chat_list/chat_list_cell_style.dart';
import 'package:chat_ui/src/chat_list/chat_list_date.dart';
import 'package:chat_ui/src/chat_list/chat_list_media_warmup.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview_text.dart';
import 'package:chat_ui/src/chat_list/chat_list_row_cell.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/gestures.dart' show LongPressGestureRecognizer;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show PlaybackClock, PlaybackPauseLayer;

/// Builds one chat's row: [cell] is the row the list would show, [onTap]
/// is the controller's tap on it. A host wraps [cell] (a swipe) or returns
/// its own; a row's height is the list's.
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

/// The chat list's skin over a [ChatListDataSource] and a
/// [ChatListController]: the folder's chats in order, the archive row above
/// them in the main folder, the next page asked as the end comes near, and a
/// retry row when a page failed.
///
/// Rows move as the order changes ([ChatListMotion]: a row slides to its
/// new place, removed rows stay under the ones sliding over them); a folder
/// switch shows the new folder at once. Every row has the same height, the
/// cell style's under the ambient text scale.
///
/// A tap is the controller's ([ChatListController.activate]: opens, one at
/// a time, or toggles while selecting), a long press selects, or toggles
/// while selecting ([ChatListController.hold]), and is felt once
/// (`ChromeHaptics.longPress`; a tap is not felt). With a [preview], a long press on a row's
/// avatar ([ChatPreviewHit]) shows the chat in a card instead, while
/// nothing is selected and no open runs; the finger's moves and lift go to
/// the card (a pull, the pin), and its expand opens the chat under the
/// controller's guard ([ChatListController.openWith]). A long press is the
/// card's hold (`PeekTiming.cardHold`) whether it previews or selects.
///
/// [actionPolicy] names the user's saved chat (its avatar is the bookmark;
/// its preview offers no mute) and the folders' pin limits (the preview
/// offers no pin past it). The view keeps the controller's offset as
/// the user scrolls and carries out its jumps and scrolls to the top, and
/// reports whether the list moves. While it moves, what plays in the rows
/// (inline emoji, thumbs) pauses: the view holds the
/// [PlaybackPauseLayer.fastScroll] layer of the content scope's clock from
/// a scroll's start to its end, so the frames go to the scroll.
///
/// The media of the top messages of the folder's first [warmMedia] chats
/// is warmed ahead of their rows ([ChatListMediaWarmup], at preload
/// priority, once per top message), so a row draws its thumb from the
/// summary without its chat ever opened, and the chat finds the content
/// fetched.
///
/// Wants a `ChromeThemeScope` (chat list tokens), a `ChromeStringsScope`
/// (chat list strings) and a `ChromeTextRoot` above it; a
/// `ContentAssetProvider` draws pictures and inline emoji.
class ChatListView extends StatefulWidget {
  /// The list of [dataSource]'s chats under [controller].
  const ChatListView({
    required this.dataSource,
    required this.controller,
    this.style = ChatListCellStyle.$Android,
    this.cellBuilder,
    this.avatarBuilder,
    this.deliveryOf,
    this.dateText = ChatListDateForm.text,
    this.now = DateTime.now,
    this.emptyBuilder,
    this.loadAhead = 10,
    this.padding = EdgeInsets.zero,
    this.archiveRow = true,
    this.preview,
    this.actionPolicy = const ChatListActionPolicy(),
    this.warmMedia = ChatListMediaWarmup.defaultCount,
    super.key,
  });

  /// How many chats from the top of the folder have their top message's
  /// media warmed ([ChatListMediaWarmup]); 0 for none.
  final int warmMedia;

  /// The chat preview a long press on a row's avatar shows; null for none.
  final ChatListPreview? preview;

  /// The account's rules for the rows' actions: the saved chat, the pin
  /// limits.
  final ChatListActionPolicy actionPolicy;

  /// The chats.
  final ChatListDataSource dataSource;

  /// The folder, opening, selection and scrolling.
  final ChatListController controller;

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

  /// How many rows before the end the next page is asked.
  final int loadAhead;

  /// Room kept around the rows inside the scroll view: a host's glass
  /// header and the safe insets, which the rows scroll under.
  final EdgeInsets padding;

  /// Whether the main folder shows the archive row when the archive has
  /// chats and the controller opens it.
  final bool archiveRow;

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
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: ChatListMotion.duration,
    value: 1,
  )..addStatusListener(_onProgressStatus);
  late final ChatListMotion<Object> _motion;
  late ScrollController _scroll;
  late List<Object> _keys;
  late Map<Object, Object> _items;
  late ChatFolder _folder;
  PlaybackClock? _clock;
  bool _pausing = false;
  ChatListMediaWarmup? _warmup;
  (ContentAssetScope, double, int)? _warmupOf;

  ChatListDataSource get _data => widget.dataSource;
  ChatListController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _take();
    _motion = ChatListMotion(keys: _keys);
    _scroll = _newScroll();
    _follow(_data, _controller);
  }

  ScrollController _newScroll() =>
      ScrollController(initialScrollOffset: _controller.offset)
        ..addListener(_onScrolled);

  void _follow(ChatListDataSource data, ChatListController controller) {
    data
      ..addChatsListener(_onChats)
      ..addPagingListener(_onPaging);
    controller
      ..addFolderListener(_onFolder)
      ..addSelectionListener(_onSelection)
      ..addJumpListener(_onJump)
      ..addScrollToTopListener(_onTop);
  }

  void _unfollow(ChatListDataSource data, ChatListController controller) {
    data
      ..removeChatsListener(_onChats)
      ..removePagingListener(_onPaging);
    controller
      ..removeFolderListener(_onFolder)
      ..removeSelectionListener(_onSelection)
      ..removeJumpListener(_onJump)
      ..removeScrollToTopListener(_onTop);
  }

  @override
  void didUpdateWidget(ChatListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller) ||
        !identical(oldWidget.dataSource, widget.dataSource)) {
      _unfollow(oldWidget.dataSource, oldWidget.controller);
      _follow(widget.dataSource, widget.controller);
      _take();
      _motion.reset(_keys);
    }
    if (oldWidget.warmMedia != widget.warmMedia) {
      _syncWarmup(ContentAssetProvider.maybeOf(context));
    } else if (!identical(oldWidget.dataSource, widget.dataSource)) {
      _warm();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _progress.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(ChatListMotion.duration);
    final scope = ContentAssetProvider.maybeOf(context);
    final clock = scope?.clock;
    if (!identical(clock, _clock)) {
      _setPausing(paused: false);
      _clock = clock;
    }
    _syncWarmup(scope);
  }

  // The warm-up of [scope] at the screen's density, made again when either
  // or the count changes; none without a scope or a count.
  void _syncWarmup(ContentAssetScope? scope) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final of = switch (scope) {
      final scope? when widget.warmMedia > 0 => (scope, dpr, widget.warmMedia),
      _ => null,
    };
    if (of == _warmupOf) return;
    _warmup?.dispose();
    _warmupOf = of;
    _warmup = switch (of) {
      (final scope, final dpr, final count) => ChatListMediaWarmup(
        scope: scope,
        preset: ChatListPreviewText.thumbPreset(dpr),
        count: count,
      ),
      null => null,
    };
    _warm();
  }

  void _warm() => _warmup?.update(_data.chatsIn(_folder));

  @override
  void dispose() {
    _warmup?.dispose();
    _setPausing(paused: false);
    _controller.reportScrolling(scrolling: false);
    _unfollow(_data, _controller);
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  bool get _showsArchive =>
      widget.archiveRow &&
      _controller.onOpenArchive != null &&
      _controller.folder == ChatFolder.main &&
      _data.chatsIn(ChatFolder.archive).isNotEmpty;

  // The rows' keys and items: the archive row first when it shows.
  void _take() {
    _folder = _controller.folder;
    final chats = _data.chatsIn(_folder);
    final archive = _showsArchive;
    _keys = [if (archive) _archiveKey, for (final chat in chats) chat.chat];
    _items = {
      if (archive) _archiveKey: _data.chatsIn(ChatFolder.archive),
      for (final chat in chats) chat.chat: chat,
    };
  }

  void _onChats(List<ChatSummary> chats) {
    _controller.retainSelected({for (final chat in chats) chat.chat});
    final oldItems = _items;
    final t = ChatListMotion.curve.transform(_progress.value);
    _take();
    if (_motion.change(_keys, t, itemOf: (key) => oldItems[key]!)) {
      _progress.forward(from: 0);
    }
    _warm();
    setState(() {});
  }

  void _onFolder(ChatFolder _) {
    _take();
    _progress.value = 1;
    _motion.reset(_keys);
    _warm();
    setState(() {});
  }

  void _onPaging(ChatListPaging _) => setState(() {});

  void _onSelection(Set<CachedChatId> _) => setState(() {});

  void _onJump(double pixels) {
    if (_scroll.hasClients) _scroll.jumpTo(pixels);
  }

  void _onTop() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  void _onScrolled() => _controller.correctOffset(_scroll.offset);

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    switch (notification) {
      case ScrollStartNotification():
        _controller.reportScrolling(scrolling: true);
        _setPausing(paused: true);
      case ScrollEndNotification():
        _controller.reportScrolling(scrolling: false);
        _setPausing(paused: false);
      default:
        break;
    }
    return false;
  }

  void _setPausing({required bool paused}) {
    if (_pausing == paused) return;
    _pausing = paused;
    _clock?.setPaused(PlaybackPauseLayer.fastScroll, paused: paused);
  }

  void _onProgressStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !_motion.moving) return;
    setState(_motion.settle);
  }

  void _askMore(int index, int count) {
    if (index < count - widget.loadAhead || !_data.hasMore) return;
    if (_data.paging != const ChatListPaging.idle()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _data.loadMore();
    });
  }

  // A long press on [chat]'s row, [width] wide: its preview when it is on
  // the avatar and a preview may open, else it selects the chat.
  PeekSession<ChatSummary>? _hold(
    BuildContext context,
    ChatSummary chat,
    LongPressStartDetails details,
    double width,
  ) {
    final preview = widget.preview;
    final onAvatar = ChatPreviewHit.inAvatarZone(
      details.localPosition,
      width,
      direction: Directionality.of(context),
    );
    if (preview == null ||
        !onAvatar ||
        _controller.selecting ||
        _controller.opening) {
      // A long press that selects, or flips a chat while selecting, is
      // felt once; a tap that flips one is not. A preview is felt by its
      // peek, so the two never play together.
      if (_controller.hold(chat)) unawaited(ChromeHaptics.longPress());
      return null;
    }
    final pinned = _data
        .chatsIn(chat.folder)
        .where((other) => other.pinnedRank != null)
        .length;
    // The view's own context, not the row's: the menu's work runs after
    // the card leaves, and the row may have moved by then.
    return preview.show(
      this.context,
      chat: chat,
      actions: preview.menu.actionsOf(
        chat,
        pinned: pinned,
        policy: widget.actionPolicy,
      ),
      origin: details.globalPosition,
      guard: (open) =>
          _controller.openWith(chat, open) == ChatListTapOutcome.opened,
    );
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
        void onTap() => _controller.activate(chat);
        final cell = ChatListRowCell(
          row: row,
          now: now,
          style: widget.style,
          growth: growth,
          dateText: widget.dateText,
          avatarBuilder: widget.avatarBuilder,
          selected: _controller.selected.contains(chat.chat),
          saved: widget.actionPolicy.isSaved(chat),
          onTap: onTap,
        );
        return _ChatListRowHold(
          onHold: (details, width) => _hold(context, chat, details, width),
          child: switch (widget.cellBuilder) {
            final build? => build(context, row, onTap, cell),
            null => cell,
          },
        );
      case final List<ChatSummary> archived:
        return ChatListArchiveCell(
          chats: archived,
          now: now,
          style: widget.style,
          growth: growth,
          dateText: widget.dateText,
          onTap: _controller.openArchive,
        );
      default:
        throw StateError('A chat list row of ${item.runtimeType}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final failed = switch (_data.paging) {
      ChatListPaging$Failed() => true,
      _ => false,
    };
    final tokens = ChromeThemeScope.chatListOf(context);
    final growth = widget.style.growthFor(
      MediaQuery.textScalerOf(context),
      ChromeTypography.of(context),
    );
    final extent = widget.style.extentWith(growth);
    final now = widget.now();
    if (_data.loaded && _keys.isEmpty && !_motion.moving && !failed) {
      if (widget.emptyBuilder case final empty?) {
        return ColoredBox(color: tokens.background, child: empty(context));
      }
    }
    return ColoredBox(
      color: tokens.background,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: AnimatedBuilder(
          animation: _progress,
          builder: (context, _) {
            final t = ChatListMotion.curve.transform(_progress.value);
            final slots = _motion.slotsFor(_keys.length);
            return CustomScrollView(
              controller: _scroll,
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
                if (failed && _data.loaded)
                  SliverToBoxAdapter(child: _RetryRow(onRetry: _data.loadMore)),
                SliverToBoxAdapter(
                  child: SizedBox(height: widget.padding.bottom),
                ),
              ],
            );
          },
        ),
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

/// A row's long press, in full: its start (with where on the row) goes to
/// [onHold], which may open a peek; the finger's moves and lift go to that
/// peek. Outside the row's cell, so a host's own cell keeps it.
class _ChatListRowHold extends StatefulWidget {
  const _ChatListRowHold({required this.onHold, required this.child});

  final PeekSession<Object>? Function(
    LongPressStartDetails details,
    double width,
  )
  onHold;
  final Widget child;

  @override
  State<_ChatListRowHold> createState() => _ChatListRowHoldState();
}

class _ChatListRowHoldState extends State<_ChatListRowHold> {
  PeekSession<Object>? _$peek;

  @override
  void dispose() {
    // The row went with the finger still down: the peek takes the lift.
    _$peek?.end();
    _$peek = null;
    super.dispose();
  }

  void _onStart(LongPressStartDetails details) {
    final width = context.size?.width ?? 0;
    _$peek = widget.onHold(details, width);
  }

  void _onMove(LongPressMoveUpdateDetails details) =>
      _$peek?.update(details.globalPosition);

  void _onEnd(LongPressEndDetails details) {
    _$peek?.end();
    _$peek = null;
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    gestures: {
      LongPressGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(duration: PeekTiming.cardHold),
            (recognizer) => recognizer
              ..onLongPressStart = _onStart
              ..onLongPressMoveUpdate = _onMove
              ..onLongPressEnd = _onEnd,
          ),
    },
    child: widget.child,
  );
}
