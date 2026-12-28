import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ArchivePullFeel,
        ArchivePullOutcome,
        ArchivePullPolicy,
        ChatDeliveryMark,
        ChatListActionPolicy,
        ChatListArchivePull,
        ChatListArchiveRow,
        ChatListArchiveSummary,
        ChatListController,
        ChatListDataSource,
        ChatListMotion,
        ChatListPaging,
        ChatListPaging$Failed,
        ChatListReorder,
        ChatListRow,
        ChatListScope,
        ChatListScope$Filter,
        ChatListScope$Folder,
        ChatListSwipeBlock,
        ChatListSwipePolicy,
        ChatListTapOutcome,
        ChatSwipeActionOf,
        ChatSwipePlace;
import 'package:chat_ui/src/chat_list/chat_avatar.dart';
import 'package:chat_ui/src/chat_list/chat_list_archive_cell.dart';
import 'package:chat_ui/src/chat_list/chat_list_archive_pull.dart';
import 'package:chat_ui/src/chat_list/chat_list_archive_pull_op.dart';
import 'package:chat_ui/src/chat_list/chat_list_archive_scroll.dart';
import 'package:chat_ui/src/chat_list/chat_list_cell_style.dart';
import 'package:chat_ui/src/chat_list/chat_list_countdown.dart';
import 'package:chat_ui/src/chat_list/chat_list_date.dart';
import 'package:chat_ui/src/chat_list/chat_list_media_warmup.dart';
import 'package:chat_ui/src/chat_list/chat_list_presence.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview_text.dart';
import 'package:chat_ui/src/chat_list/chat_list_row_cell.dart';
import 'package:chat_ui/src/chat_list/chat_list_swipe_cell.dart';
import 'package:chat_ui/src/presence/chat_activity_text.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart' show LongPressGestureRecognizer;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show Ticker;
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
/// (`ChromeMoment.rowHeld`; a tap is not felt). With a [preview], a long press on a row's
/// avatar ([ChatPreviewHit]) shows the chat in a card instead, while
/// nothing is selected and no open runs; the finger's moves and lift go to
/// the card (a pull, the pin), and its expand opens the chat under the
/// controller's guard ([ChatListController.openWith]). A long press is a
/// list row's hold (`PeekTiming.rowHold`, 500 ms: the platform's tap
/// timeout and long press in a row) whether it previews, selects or lifts.
///
/// While chats are selected, a long press on a pinned chat lifts it
/// ([ChatListController.lift], felt once): the row follows the finger over
/// the list, opaque and raised, the other pinned chats slide out of its
/// way ([ChatListMotion]) as it passes their middles, the list scrolls by
/// itself while the row is held at its top or bottom edge, and the lift
/// ends where the finger lifts ([ChatListController.drop]: the host's
/// `onReorderPinned` takes the new order). Only pinned chats lift, and
/// only among their folder's pinned chats.
///
/// A row swipes aside from its end edge to show the list's one swipe
/// action ([ChatListSwipeCell]: the controller's
/// [ChatListController.swipeAction], the row's offer from
/// [ChatListController.swipeOf]), under [swipePolicy] (null: the platform's
/// preset; on the web by the window's width class and the input class). A
/// row flown out keeps its slot empty while the rows below rise into it.
/// A row does not swipe while chats are selected, a preview is up, an
/// open runs, the rows slide, or another row swipes.
///
/// One row is pressed at a time: a finger that comes down while another
/// is on a row presses nothing (no tap, no long press, no preview), and
/// no row takes a press while the rows slide to a new order.
///
/// The archive row ([ChatListArchiveCell]) heads the main folder while the
/// archive has chats and the controller opens it; a tap opens the archive
/// ([ChatListController.openArchive]), a long press (or a secondary
/// click) opens its menu in [archiveMenuLook], felt once: "mark all as
/// read" while an archived chat is unread ([onMarkArchiveRead]), and "hide
/// above the list" or "pin in the list" ([ChatListController.hideArchive],
/// [ChatListController.pinArchive]). Hidden, the row stays above the
/// list's top where [archivePull] pulls: the list starts under it, a fling
/// and a scroll to the top stop under it, and a pull down into it follows
/// the finger by the pull's share ([ChatListArchivePull]) under an opaque
/// band at the top padding ([ChatListArchivePullCover]) that arms and,
/// released armed, reveals the row ([ChatListController.revealArchive]);
/// scrolled fully away it is hidden again
/// ([ChatListController.concealArchive]). Hidden or shown, the row draws
/// only below the top padding, never under a host's header there, and
/// [onScrolled] counts from under it. Where the policy
/// has no pull a hidden archive leaves the list: the host offers it in its
/// own menu.
///
/// The row files are dragged over is lit while the controller names it
/// ([ChatListController.dropTarget]); [ChatListController.chatAt] tells which
/// one that is.
///
/// A back ([ChatListController.back]) with chats selected ends the
/// selection (each check runs its way out) and the page stays; with none
/// it is the page's.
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
    this.presence,
    this.archivePull = ArchivePullPolicy.$Android,
    this.archiveMenuLook = const GlassMenuLook(),
    this.onMarkArchiveRead,
    this.swipePolicy,
    this.swipeStyle = ChatListSwipeStyle.$Android,
    this.onScrolled,
    this.collapseExtent = 0,
    this.namesViewOnce,
    super.key,
  });

  /// Whether a voice message or a round video that can be opened once is
  /// named as such in its row ("One-time voice message"); null for the
  /// platform's ([MessagePreviewPolicy.chatList]).
  final bool? namesViewOnce;

  /// How rows swipe; null for the platform's preset
  /// ([ChatListSwipePolicy.forPlatform], on the web by the window's width
  /// class and the input class).
  final ChatListSwipePolicy? swipePolicy;

  /// What a row swiped aside shows under it.
  final ChatListSwipeStyle swipeStyle;

  /// How a hidden archive row comes back: a pull and its numbers, or none
  /// (the host's menu).
  final ArchivePullPolicy archivePull;

  /// The look of the archive row's menu.
  final ChromeMenuLook archiveMenuLook;

  /// Reads the unread archived chats (the archive row menu's "mark all as
  /// read"); null leaves the row out of the menu.
  final ValueChanged<Set<CachedChatId>>? onMarkArchiveRead;

  /// Who is typing in each chat and whether a direct chat's user is
  /// online: the row's send action in its preview's place and the online
  /// dot. Read for the rows on screen only; null shows neither.
  final ChatListPresence? presence;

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

  /// Hears how far the rows are scrolled past the list's top, never below
  /// 0: the first chat's row under an archive row that is hidden or shown
  /// by a pull (so neither the reveal nor the conceal moves it), else the
  /// first row. Heard as the list moves, after its first layout, and when a
  /// hidden archive row comes or goes above the rows.
  ///
  /// A host's header that collapses with the rows (a search band, a
  /// shadow once the rows leave the top) follows it. An offset the list's
  /// new size corrects (rows went from under a scrolled list) is heard
  /// after the frame, so the header always agrees with the rows.
  final ValueChanged<double>? onScrolled;

  /// How far the host's header collapses with the rows past the list's
  /// top ([onScrolled]): a search band's height; 0 for a header that does
  /// not.
  ///
  /// | Case | The list |
  /// | --- | --- |
  /// | rows shorter than the screen | room under the last row, so the list still scrolls this far past its top, plus the archive row's height while that row is in the list: the header can always collapse whole |
  /// | a fling toward the top over a hidden archive row | stops this far under the row: the header stays collapsed; a drag opens it, then pulls |
  /// | a scroll to the top ([ChatListController.scrollToTop]) | runs to the top: the header opens |
  final double collapseExtent;

  /// Whether the main folder shows the archive row when the archive has
  /// chats and the controller opens it (hidden, only where [archivePull]
  /// pulls).
  final bool archiveRow;

  /// How long a dropped pinned row takes to glide into its slot: 250 ms.
  static const Duration dropSettle = Duration(milliseconds: 250);

  /// The dropped row's glide: slow at both ends.
  static const Curve dropSettleCurve = Curves.easeInOutSine;

  @override
  State<ChatListView> createState() => _ChatListViewState();
}

// The archive row's key: no chat id can equal it.
const Object _archiveKey = _ArchiveRowKey();

final class _ArchiveRowKey {
  const _ArchiveRowKey();
}

// The archive row's share below the list's top padding: the row heads the
// list, so the list's offset is how much of it is above the padding.
final class _ArchiveRowClipper extends CustomClipper<Rect> {
  _ArchiveRowClipper(this.scroll) : super(reclip: scroll);

  final ScrollController scroll;

  @override
  Rect getClip(Size size) {
    final above = scroll.hasClients
        ? scroll.offset.clamp(0.0, size.height)
        : 0.0;
    return Rect.fromLTRB(0, above, size.width, size.height);
  }

  @override
  bool shouldReclip(_ArchiveRowClipper oldClipper) =>
      !identical(oldClipper.scroll, scroll);
}

class _ChatListViewState extends State<ChatListView>
    with TickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: ChatListMotion.duration,
    value: 1,
  )..addStatusListener(_onProgressStatus);
  late final ChatListMotion<Object> _motion;
  late ChatListScrollController _scroll;
  late final ChatListArchiveScroll _archiveScroll = ChatListArchiveScroll(
    pull: ChatListArchivePull(policy: widget.archivePull),
    hidden: () => _rowHidden,
    top: () => _rowExtent,
    onOutcome: _onPullOutcome,
    onFeel: _onPullFeel,
    scale: (duration) => _speed.scale(duration),
    collapse: () => widget.collapseExtent,
    onCorrected: _onCorrected,
  );
  ChromeMotionSpeed _speed = ChromeMotionSpeed.normal;

  // The rows' height, as the last build measured it.
  double _rowExtent = 0;

  // Whether the archive row is in the list, as of the last take.
  bool _archiveInList = false;

  // The archive row's state as last heard, for its change's event.
  late ChatListArchiveRow _archiveRowWas;

  // The archive row's menu while it is up.
  ChromeMenuHandle? _archiveMenu;
  late List<Object> _keys;
  late Map<Object, Object> _items;
  late ChatListScope _scope;
  PlaybackClock? _clock;
  bool _pausing = false;
  ChatListMediaWarmup? _warmup;
  (ContentAssetScope, double, int)? _warmupOf;

  // One row pressed at a time, and none while the rows slide.
  late final _RowPointerGate _gate = _RowPointerGate(
    busy: () => _motion.moving,
  );

  // The chats whose rows flew out: their slots stay empty while the rows
  // below rise into them.
  final Set<Object> _flown = {};

  // Peeks up from a row's hold.
  int _peeks = 0;

  // The lifted row, while a pinned chat moves.
  _Lift? _lift;
  final GlobalKey _listKey = GlobalKey();
  late final Ticker _edgeScroll = createTicker(_onEdgeTick);

  // The dropped row's way back into its slot.
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: ChatListView.dropSettle,
  )..addStatusListener(_onSettled);

  ChatListDataSource get _data => widget.dataSource;
  ChatListController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _archiveRowWas = _controller.archiveRow;
    _take();
    _motion = ChatListMotion(keys: _keys);
    _scroll = _newScroll();
    _follow(_data, _controller);
    // The list may start elsewhere than the kept offset (under a hidden
    // archive row): the controller keeps where it is.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _controller.correctOffset(_scroll.offset);
        _reportScrolled();
      }
    });
  }

  ChatListScrollController _newScroll() => ChatListScrollController(
    scroll: _archiveScroll,
    // Read at the first layout, the rows' height known by then: a hidden
    // row starts above the list's top.
    initialOffsetOf: () => _rowHidden && _controller.offset < _rowExtent
        ? _rowExtent
        : _controller.offset,
  )..addListener(_onScrolled);

  void _follow(ChatListDataSource data, ChatListController controller) {
    data
      ..addChatsListener(_onChats)
      ..addFiltersListener(_onFilters)
      ..addPagingListener(_onPaging);
    controller
      ..addScopeListener(_onScope)
      ..addSelectionListener(_onSelection)
      ..addJumpListener(_onJump)
      ..addScrollToTopListener(_onTop)
      ..addReorderListener(_onReorder)
      ..addArchiveListener(_onArchive)
      ..addDropTargetListener(_onDropTarget)
      ..attachRows(_chatAt);
  }

  void _unfollow(ChatListDataSource data, ChatListController controller) {
    data
      ..removeChatsListener(_onChats)
      ..removeFiltersListener(_onFilters)
      ..removePagingListener(_onPaging);
    controller
      ..removeScopeListener(_onScope)
      ..removeSelectionListener(_onSelection)
      ..removeJumpListener(_onJump)
      ..removeScrollToTopListener(_onTop)
      ..removeReorderListener(_onReorder)
      ..removeArchiveListener(_onArchive)
      ..removeDropTargetListener(_onDropTarget)
      ..detachRows(_chatAt);
  }

  @override
  void didUpdateWidget(ChatListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller) ||
        !identical(oldWidget.dataSource, widget.dataSource)) {
      _unfollow(oldWidget.dataSource, oldWidget.controller);
      _follow(widget.dataSource, widget.controller);
      _archiveRowWas = widget.controller.archiveRow;
      _take();
      _motion.reset(_keys);
    }
    _archiveScroll.pull.policy = widget.archivePull;
    if (oldWidget.warmMedia != widget.warmMedia) {
      _syncWarmup(ContentAssetProvider.maybeOf(context));
    } else if (!identical(oldWidget.dataSource, widget.dataSource)) {
      _warm();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speed = ChromeMotionScope.of(context).speed;
    _progress.duration = _speed.scale(ChatListMotion.duration);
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

  void _warm() => _warmup?.update(_data.chatsOf(_scope));

  @override
  void dispose() {
    _edgeScroll.dispose();
    _settle.dispose();
    _archiveMenu?.close();
    _archiveScroll.dispose();
    _controller.cancelLift();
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
      _controller.scope == ChatListScope.main &&
      (_controller.archiveRow == ChatListArchiveRow.pinned ||
          widget.archivePull.pulls) &&
      _data.chatsIn(ChatFolder.archive).isNotEmpty;

  // Whether the archive row is in the list and hidden above its top.
  bool get _rowHidden =>
      _archiveInList &&
      widget.archivePull.pulls &&
      _controller.archiveRow == ChatListArchiveRow.hidden;

  // Where the list's top is: under a hidden archive row.
  double get _top => _rowHidden ? _rowExtent : 0;

  // Where the list's top is for the host's header: under the archive row
  // while it is hidden or shown by a pull, so neither the reveal nor the
  // conceal moves the header; only a pinned row is part of the rows.
  double get _headerTop =>
      _archiveInList &&
          widget.archivePull.pulls &&
          _controller.archiveRow != ChatListArchiveRow.pinned
      ? _rowExtent
      : 0;

  // The rows' keys and items: the archive row first when it shows.
  void _take() {
    _scope = _controller.scope;
    final chats = _data.chatsOf(_scope);
    final archive = _showsArchive;
    _archiveInList = archive;
    _keys = [if (archive) _archiveKey, ..._orderOf(chats)];
    _items = {
      if (archive) _archiveKey: _data.chatsIn(ChatFolder.archive),
      for (final chat in chats) chat.chat: chat,
    };
  }

  // The ids of [chats] in order, the pinned ones as a lift has them: the
  // pinned chats it does not name first (pinned meanwhile), then its order.
  List<CachedChatId> _orderOf(List<ChatSummary> chats) {
    final reorder = _controller.reorder;
    final ids = [for (final chat in chats) chat.chat];
    if (reorder == null) return ids;
    final pinned = [
      for (final chat in chats)
        if (chat.pinnedRank != null) chat.chat,
    ];
    final present = {...pinned};
    final named = {...reorder.order};
    return [
      for (final chat in pinned)
        if (!named.contains(chat)) chat,
      for (final chat in reorder.order)
        if (present.contains(chat)) chat,
      for (final chat in chats)
        if (chat.pinnedRank == null) chat.chat,
    ];
  }

  // The scope's pinned chats in order (a filter's own pins in a filter).
  List<CachedChatId> get _pinned => [
    for (final chat in _data.chatsOf(_scope))
      if (chat.pinnedRank != null) chat.chat,
  ];

  void _onChats(List<ChatSummary> chats) {
    _controller.retainSelected({for (final chat in chats) chat.chat});
    // The lifted chat left the folder's pinned chats (unpinned, moved,
    // deleted elsewhere): it goes back with the rest.
    if (_controller.reorder case final reorder?
        when !_pinned.contains(reorder.chat)) {
      _controller.cancelLift();
    }
    final oldItems = _items;
    final hadArchive = _archiveInList;
    final t = ChatListMotion.curve.transform(_progress.value);
    _take();
    if (hadArchive != _archiveInList &&
        widget.archivePull.pulls &&
        _controller.archiveRow == ChatListArchiveRow.hidden) {
      // A hidden row came or went above the rows: they stay put, and the
      // row stays out of view.
      _archiveScroll.shiftBy(_archiveInList ? _rowExtent : -_rowExtent);
      _progress.value = 1;
      _motion.reset(_keys);
    } else if (_motion.change(_keys, t, itemOf: (key) => oldItems[key]!)) {
      _progress.forward(from: 0);
    }
    _warm();
    setState(() {});
  }

  // --- Archive row ----------------------------------------------------------

  // The row's state changed: hidden from pinned, the list scrolls it away
  // (where there is no pull, it leaves the list and the rows rise).
  void _onArchive(ChatListArchiveRow row) {
    _report(ChatListArchivePullOp.rowState, row: _archiveRowWas);
    _archiveRowWas = row;
    final oldItems = _items;
    final t = ChatListMotion.curve.transform(_progress.value);
    _take();
    if (_motion.change(_keys, t, itemOf: (key) => oldItems[key]!)) {
      _progress.forward(from: 0);
    }
    if (row == ChatListArchiveRow.hidden &&
        _rowHidden &&
        !_archiveScroll.tracking &&
        !_archiveScroll.settling &&
        _scroll.hasClients &&
        _scroll.offset < _rowExtent) {
      unawaited(
        _scroll.animateTo(
          _rowExtent,
          duration: _speed.scale(ChromeArchiveTiming.settle.duration),
          curve: ChromeArchiveTiming.settle.curve,
        ),
      );
    }
    // The list's top moved with the row (hidden or not): the rows' distance
    // past it changed though nothing scrolled.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reportScrolled();
    });
    setState(() {});
  }

  void _onPullOutcome(ArchivePullOutcome outcome) {
    if (!mounted) return;
    _report(
      ChatListArchivePullOp.pullReleased,
      outcome: switch (outcome) {
        ArchivePullOutcome.reveal => 'reveal',
        ArchivePullOutcome.conceal => 'conceal',
      },
    );
    if (outcome == ArchivePullOutcome.reveal) _controller.revealArchive();
  }

  void _onPullFeel(ArchivePullFeel feel) {
    if (!mounted) return;
    _report(switch (feel) {
      ArchivePullFeel.armed => ChatListArchivePullOp.pullArmed,
      ArchivePullFeel.disarmed => ChatListArchivePullOp.pullDisarmed,
    });
    ChromeCues.play(ChromeMoment.pullArmed);
  }

  // One pull event: offsets and states, never a title.
  void _report(
    ChatListArchivePullOp op, {
    String? outcome,
    ChatListArchiveRow? row,
    double? from,
    double? to,
  }) {
    final diagnostics = ChatDiagnostics.current;
    if (!diagnostics.isEnabled(ChatEventLevel.debug)) return;
    final offset = _scroll.hasClients ? _scroll.offset : null;
    diagnostics.emit(
      ChatEventLevel.debug,
      ChatEventCategory.chatList,
      op,
      fields: () => switch (op) {
        ChatListArchivePullOp.pullArmed || ChatListArchivePullOp.pullDisarmed =>
          {'shown': _archiveScroll.pull.shown, 'extent': _rowExtent},
        ChatListArchivePullOp.pullReleased => {
          'outcome': ?outcome,
          'offset': ?offset,
          'extent': _rowExtent,
          'shown': _archiveScroll.pull.shown,
          'heldMs': ?_archiveScroll.pull.held?.inMilliseconds,
        },
        ChatListArchivePullOp.pullSettled => {
          'offset': ?offset,
          'row': _controller.archiveRow.name,
        },
        ChatListArchivePullOp.rowState => {
          'from': ?row?.name,
          'to': _controller.archiveRow.name,
          'offset': ?offset,
        },
        ChatListArchivePullOp.offsetCorrected => {
          'from': ?from,
          'to': ?to,
          'scrolled': ?_scrolled,
        },
      },
    );
  }

  // A long press on the archive row: its menu, which the finger may slide
  // over. Refused while selecting, while an open runs, or while one is up.
  _RowHoldSession? _holdArchive(
    ChatListArchiveSummary summary,
    LongPressStartDetails details,
    double width,
    double rowTop,
  ) {
    final left = details.globalPosition.dx - details.localPosition.dx;
    final handle = _openArchiveMenu(
      summary,
      Rect.fromLTWH(left, rowTop, width, _rowExtent),
      byHold: true,
    );
    return switch (handle) {
      final handle? => _MenuHold(handle),
      null => null,
    };
  }

  ChromeMenuHandle? _openArchiveMenu(
    ChatListArchiveSummary summary,
    Rect anchor, {
    required bool byHold,
  }) {
    if (_archiveMenu != null ||
        _controller.selecting ||
        _controller.opening ||
        !mounted) {
      return null;
    }
    final strings = ChromeStringsScope.chatListOf(context).archive;
    final hidden = _controller.archiveRow.isHidden;
    final markRead = widget.onMarkArchiveRead;
    final handle = _archiveMenu = ChromeMenu.show(
      context,
      anchor: anchor,
      look: widget.archiveMenuLook,
      byHold: byHold,
      entries: [
        if (markRead != null && summary.hasUnread)
          ChromeMenuEntry.action(
            id: 'archive-read',
            icon: const ChromeIcon(ChromeIconId.markRead),
            label: strings.markAllAsRead,
            onSelected: () => markRead(summary.unread),
          ),
        if (hidden)
          ChromeMenuEntry.action(
            id: 'archive-pin',
            icon: const ChromeIcon(ChromeIconId.pin),
            label: strings.pin,
            onSelected: _controller.pinArchive,
          )
        else
          ChromeMenuEntry.action(
            id: 'archive-hide',
            icon: const ChromeIcon(ChromeIconId.moveUp),
            label: strings.hide,
            onSelected: _controller.hideArchive,
          ),
      ],
    );
    unawaited(
      handle.closed.then((_) {
        if (identical(_archiveMenu, handle)) _archiveMenu = null;
      }),
    );
    return handle;
  }

  Widget _archiveRowOf(
    BuildContext context,
    List<ChatSummary> archived,
    ChatListLineGrowth growth,
  ) {
    final summary = ChatListArchiveSummary.of(archived);
    final cell = ChatListArchiveCell(
      summary: summary,
      style: widget.style,
      growth: growth,
      hidden: _controller.archiveRow.isHidden,
      onTap: _controller.openArchive,
    );
    return _ChatListRowHold(
      gate: _gate,
      onHold: (details, width, top) =>
          _holdArchive(summary, details, width, top),
      child: Builder(
        builder: (context) => GestureDetector(
          onSecondaryTapUp: (details) {
            final box = context.findRenderObject();
            if (box is! RenderBox || !box.hasSize) return;
            _openArchiveMenu(
              summary,
              box.localToGlobal(Offset.zero) & box.size,
              byHold: false,
            );
          },
          // Its swipe hides it while pinned and pins it while pulled into
          // view (the controller runs both).
          child: ChatListSwipeCell(
            controller: _controller,
            chat: null,
            offer: () => ChatSwipeActionOf.archiveRow(
              action: _controller.swipeActionUnder(
                _swipePolicy,
                filters: !_data.filters.isEmpty,
              ),
              hidden: _controller.archiveRow.isHidden,
              filters: !_data.filters.isEmpty,
            ),
            policy: _swipePolicy,
            style: widget.swipeStyle,
            blocks: _swipeBlocks,
            child: cell,
          ),
        ),
      ),
    );
  }

  // The archive row as the list draws it: a row that is not pinned draws
  // only its share below the list's top padding (none at rest), so it
  // never shows under a host's header there.
  Widget _clippedArchive(Widget row) => switch (widget.archivePull.pulls &&
      _controller.archiveRow != ChatListArchiveRow.pinned) {
    true => ClipRect(clipper: _ArchiveRowClipper(_scroll), child: row),
    false => row,
  };

  // The pull's band at the list's top padding while a pull runs or
  // settles: as tall as the row's visible share plus the pull past its
  // top, over the row and the gap above it.
  Widget _pullBand() => ListenableBuilder(
    listenable: Listenable.merge([
      _scroll,
      _archiveScroll.armed,
      _archiveScroll.revealing,
    ]),
    builder: (context, _) {
      final revealing = _archiveScroll.revealing.value;
      final pulling = _archiveScroll.tracking || _archiveScroll.settling;
      final hidden = _controller.archiveRow == ChatListArchiveRow.hidden;
      if (!_archiveInList ||
          !_scroll.hasClients ||
          !pulling ||
          !(hidden || revealing)) {
        return const SizedBox.shrink();
      }
      final height = _rowExtent - _scroll.offset;
      if (height <= 0) return const SizedBox.shrink();
      return IgnorePointer(
        child: SizedBox(
          height: height,
          child: ChatListArchivePullCover(
            key: const ValueKey<String>('chat-list-archive-pull'),
            armed: _archiveScroll.armed.value,
            leaving: revealing,
          ),
        ),
      );
    },
  );

  // A filter's rule or pins changed: its rows move as a change of the
  // chats does. A folder's rows are not the filters'.
  void _onFilters(ChatFilters _) {
    if (_scope case ChatListScope$Filter()) _onChats(_data.chats);
  }

  void _onScope(ChatListScope _) {
    _take();
    _progress.value = 1;
    _motion.reset(_keys);
    _warm();
    setState(() {});
  }

  void _onPaging(ChatListPaging _) => setState(() {});

  void _onSelection(Set<CachedChatId> _) => setState(() {});

  // The order moved under a lifted chat (or the lift ended): the rows slide
  // to it as they slide to any new order.
  void _onReorder(ChatListReorder? reorder) {
    if (reorder == null) {
      _edgeScroll.stop();
      _settleLift();
    }
    final oldItems = _items;
    final t = ChatListMotion.curve.transform(_progress.value);
    _take();
    if (_motion.change(_keys, t, itemOf: (key) => oldItems[key]!)) {
      _progress.forward(from: 0);
    }
    setState(() {});
  }

  // --- Lift ---------------------------------------------------------------

  // The lift ended: the row glides from where the finger left it into its
  // chat's slot, then the slot shows it. A chat no longer in the list ends
  // the lift at once.
  void _settleLift() {
    final lift = _lift;
    if (lift == null || lift.settling) return;
    final index = _keys.indexOf(lift.chat.chat);
    if (index < 0 || !_scroll.hasClients) {
      _lift = null;
      return;
    }
    lift
      ..settleFrom = lift.top
      ..settleTo = widget.padding.top + index * _extent - _scroll.offset;
    _settle.forward(from: 0);
  }

  void _onSettled(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() => _lift = null);
  }

  // Where the lifted row is drawn, over the list's top.
  double _liftTop(_Lift lift) => switch (lift) {
    _Lift(settling: true, :final settleFrom, :final settleTo) =>
      settleFrom! +
          (settleTo! - settleFrom) *
              ChatListView.dropSettleCurve.transform(_settle.value),
    _ => lift.top,
  };

  // A long press on pinned [chat]'s row while selecting, at [global], the
  // row's top at [rowTop] (global): lifts it, felt once.
  _RowHoldSession? _startLift(ChatSummary chat, Offset global, double rowTop) {
    final list = _listKey.currentContext?.findRenderObject();
    if (list is! RenderBox || !list.hasSize) return null;
    // One lift at a time: a dropped row still gliding home is not lifted.
    if (_lift != null) return null;
    if (!_controller.lift(chat.chat, _pinned)) return null;
    ChromeCues.play(ChromeMoment.rowLifted);
    final top = list.globalToLocal(Offset(0, rowTop)).dy;
    setState(() {
      _lift = _Lift(
        chat: chat,
        fingerStart: global.dy,
        topStart: top,
        top: top,
      );
    });
    return _LiftSession(this);
  }

  void _moveLift(Offset global) {
    final lift = _lift;
    if (lift == null || lift.settling) return;
    setState(() => lift.top = lift.topStart + global.dy - lift.fingerStart);
    _placeLift();
    _syncEdgeScroll();
  }

  void _endLift() {
    _edgeScroll.stop();
    _controller.drop();
  }

  // The lifted row's place among the pinned chats: the slot its middle is
  // over, counted from the first pinned row.
  void _placeLift() {
    final lift = _lift;
    if (lift == null || !_scroll.hasClients) return;
    final extent = _extent;
    final middle = _scroll.offset + lift.top + extent / 2 - widget.padding.top;
    final slot = (middle / extent).floor();
    final first = _keys.indexWhere((key) => key is CachedChatId);
    if (first < 0) return;
    _controller.moveLifted(slot - first);
  }

  void _onDropTarget(CachedChatId? _) => setState(() {});

  // The chat whose row is at [global], as the rows are once they have slid to
  // their places.
  CachedChatId? _chatAt(Offset global) {
    final under = switch (_listKey.currentContext?.findRenderObject()) {
      final RenderBox list when list.hasSize && _scroll.hasClients => (
        at: list.globalToLocal(global),
        list: Offset.zero & list.size,
      ),
      _ => null,
    };
    if (under == null) return null;
    final (:at, :list) = under;
    if (!widget.padding.deflateRect(list).contains(at)) return null;
    final index = (at.dy - widget.padding.top + _scroll.offset) ~/ _extent;
    return switch (_keys.elementAtOrNull(index)) {
      final CachedChatId chat => chat,
      _ => null,
    };
  }

  double get _extent => widget.style.extentWith(
    widget.style.growthFor(
      MediaQuery.textScalerOf(context),
      ChromeTypography.of(context),
    ),
  );

  // How far into the list's top or bottom edge the lifted row is: the list
  // scrolls while it is there, faster the deeper it goes.
  static const double _edge = 48;
  static const double _edgeSpeed = 12;

  double _edgeDepth() {
    final lift = _lift;
    final list = _listKey.currentContext?.findRenderObject();
    if (lift == null || list is! RenderBox || !list.hasSize) return 0;
    final top = widget.padding.top + _edge;
    final bottom = list.size.height - widget.padding.bottom - _edge;
    if (lift.top < top) return (lift.top - top) / _edge;
    if (lift.top + _extent > bottom) {
      return (lift.top + _extent - bottom) / _edge;
    }
    return 0;
  }

  void _syncEdgeScroll() {
    final deep = _edgeDepth() != 0;
    if (deep && !_edgeScroll.isActive) {
      unawaited(_edgeScroll.start());
    } else if (!deep && _edgeScroll.isActive) {
      _edgeScroll.stop();
    }
  }

  void _onEdgeTick(Duration _) {
    final depth = _edgeDepth().clamp(-1.0, 1.0);
    if (depth == 0 || !_scroll.hasClients) {
      _edgeScroll.stop();
      return;
    }
    final position = _scroll.position;
    final to = (position.pixels + depth * depth.abs() * _edgeSpeed).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (to == position.pixels) return;
    _scroll.jumpTo(to);
    _placeLift();
  }

  void _onJump(double pixels) {
    if (_scroll.hasClients) _scroll.jumpTo(pixels);
  }

  void _onTop() {
    // A hidden archive row stays above the top.
    if (!_scroll.hasClients || _scroll.offset <= _top) return;
    _archiveScroll.toTop = true;
    unawaited(
      _scroll
          .animateTo(
            _top,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() => _archiveScroll.toTop = false),
    );
  }

  // The list's new size moved its offset with no scroll: logged.
  void _onCorrected(double from, double to) {
    if (!mounted) return;
    _report(ChatListArchivePullOp.offsetCorrected, from: from, to: to);
  }

  // How far the rows were last heard scrolled past the top.
  double? _scrolled;

  void _reportScrolled() {
    final onScrolled = widget.onScrolled;
    if (onScrolled == null || !_scroll.hasClients) return;
    final scrolled = math.max(0, _scroll.offset - _headerTop).toDouble();
    if (scrolled == _scrolled) return;
    _scrolled = scrolled;
    onScrolled(scrolled);
  }

  void _onScrolled() {
    final pixels = _scroll.offset;
    _controller.correctOffset(pixels);
    _archiveScroll.moved(pixels);
    _reportScrolled();
    _concealAway();
  }

  // A shown archive row scrolled fully away is hidden again; never during
  // the pull's own settle, which ends at the row's top.
  void _concealAway() {
    if (_controller.archiveRow == ChatListArchiveRow.shown &&
        _archiveInList &&
        !_archiveScroll.settling &&
        _scroll.hasClients &&
        _scroll.offset >= _rowExtent) {
      _controller.concealArchive();
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    switch (notification) {
      case ScrollStartNotification(:final dragDetails):
        if (dragDetails != null) {
          _archiveScroll
            ..settling = false
            ..settleTo = null;
        }
        _controller.reportScrolling(scrolling: true);
        _setPausing(paused: true);
      case ScrollEndNotification():
        if (_archiveScroll.settling) _report(ChatListArchivePullOp.pullSettled);
        _archiveScroll.settled();
        _concealAway();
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
    setState(() {
      _motion.settle();
      _flown.removeWhere((key) => !_items.containsKey(key));
    });
  }

  bool get _namesViewOnce =>
      widget.namesViewOnce ??
      switch (defaultTargetPlatform) {
        _ when kIsWeb => MessagePreviewPolicy.web,
        TargetPlatform.android ||
        TargetPlatform.fuchsia => MessagePreviewPolicy.android,
        TargetPlatform.iOS => MessagePreviewPolicy.ios,
        TargetPlatform.macOS ||
        TargetPlatform.windows ||
        TargetPlatform.linux => MessagePreviewPolicy.desktop,
      }.chatList.namesViewOnce;

  ChatListSwipePolicy get _swipePolicy =>
      widget.swipePolicy ??
      ChatListSwipePolicy.forPlatform(
        defaultTargetPlatform,
        web: kIsWeb,
        compact: ChromeWidthClass.of(context) == ChromeWidthClass.compact,
        touch: ChromeInputClass.of(context).isTouch,
      );

  // Where the rows are listed, for the swipe's rules: a filter that leaves
  // read chats out flies a chat read by its swipe out of it.
  ChatSwipePlace get _swipePlace => switch (_scope) {
    ChatListScope$Folder(folder: ChatFolder.archive) => ChatSwipePlace.archive,
    ChatListScope$Folder() => ChatSwipePlace.main,
    ChatListScope$Filter(:final id) =>
      (_data.filters.byId(id)?.excludeRead ?? false)
          ? ChatSwipePlace.unreadFilter
          : ChatSwipePlace.filter,
  };

  Set<ChatListSwipeBlock> _swipeBlocks() => {
    if (_motion.moving) ChatListSwipeBlock.rowsMoving,
    if (_peeks > 0) ChatListSwipeBlock.peeking,
  };

  void _askMore(int index, int count) {
    if (index < count - widget.loadAhead || !_data.hasMore) return;
    if (_data.paging != const ChatListPaging.idle()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _data.loadMore();
    });
  }

  // A long press on [chat]'s row, [width] wide: its preview when it is on
  // the avatar and a preview may open, else it selects the chat.
  _RowHoldSession? _hold(
    BuildContext context,
    ChatSummary chat,
    LongPressStartDetails details,
    double width,
    double rowTop,
  ) {
    // While selecting, a pinned chat lifts to move; any other flips.
    if (_controller.selecting && chat.pinnedRank != null) {
      return _startLift(chat, details.globalPosition, rowTop);
    }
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
      if (_controller.hold(chat)) ChromeCues.play(ChromeMoment.rowHeld);
      return null;
    }
    final pinned = _data
        .chatsOf(switch (_scope) {
          ChatListScope$Filter() => _scope,
          ChatListScope$Folder() => ChatListScope.folder(chat.folder),
        })
        .where((other) => other.pinnedRank != null)
        .length;
    // The view's own context, not the row's: the menu's work runs after
    // the card leaves, and the row may have moved by then.
    final peek = preview.show(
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
    return switch (peek) {
      final peek? => _PeekHold(peek, this),
      null => null,
    };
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
        final saved = widget.actionPolicy.isSaved(chat);
        Widget cellOf(
          BuildContext context, {
          required ChatActivityLabel? activity,
          required bool? online,
        }) => ChatListCountdown(
          preview: row.preview,
          now: widget.now,
          builder: (context, now) {
            final cell = ChatListRowCell(
              row: row,
              namesViewOnce: _namesViewOnce,
              now: now,
              style: widget.style,
              growth: growth,
              dateText: widget.dateText,
              avatarBuilder: widget.avatarBuilder,
              selected: _controller.selected.contains(chat.chat),
              reordering: _controller.selecting,
              dropTarget: _controller.dropTarget == chat.chat,
              saved: saved,
              activity: activity,
              online: online,
              onTap: onTap,
            );
            return switch (widget.cellBuilder) {
              final build? => build(context, row, onTap, cell),
              null => cell,
            };
          },
        );

        final policy = _swipePolicy;
        return _ChatListRowHold(
          gate: _gate,
          onHold: (details, width, top) =>
              _hold(context, chat, details, width, top),
          child: ChatListSwipeCell(
            controller: _controller,
            chat: chat.chat,
            offer: () => _controller.swipeOf(
              chat,
              policy: policy,
              place: _swipePlace,
              filters: !_data.filters.isEmpty,
              actionPolicy: widget.actionPolicy,
            ),
            policy: policy,
            style: widget.swipeStyle,
            blocks: _swipeBlocks,
            onFlownOut: () => _flown.add(chat.chat),
            onReturned: () => _flown.remove(chat.chat),
            child: switch (widget.presence) {
              final presence? => ChatListPresenceRow(
                presence: presence,
                chat: chat,
                saved: saved,
                builder: cellOf,
              ),
              null => cellOf(context, activity: null, online: null),
            },
          ),
        );
      case final List<ChatSummary> archived:
        return _clippedArchive(_archiveRowOf(context, archived, growth));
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
    _rowExtent = extent;
    final now = widget.now();
    if (_data.loaded && _keys.isEmpty && !_motion.moving && !failed) {
      if (widget.emptyBuilder case final empty?) {
        return ColoredBox(color: tokens.background, child: empty(context));
      }
    }
    final lift = _lift;
    final list = ColoredBox(
      key: _listKey,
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
              physics: ChatListArchivePhysics(_archiveScroll),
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
                              // A row flown out stays out while the rows
                              // below rise into its slot.
                              if (!_flown.contains(ghost.key))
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
                                    // The lifted chat's slot stays empty:
                                    // its row is over the list.
                                    opacity: lift?.chat.chat == key
                                        ? 0
                                        : _motion.opacityOf(key, t),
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
                // Room under a list shorter than the screen: it still
                // scrolls past its top by the archive row (in the list,
                // pinned or hidden) and the header's collapse, so a hidden
                // row stays above the top and the header can collapse
                // whole.
                if (_keys.isNotEmpty)
                  SliverLayoutBuilder(
                    builder: (context, constraints) => SliverToBoxAdapter(
                      child: SizedBox(
                        height: math.max(
                          0,
                          constraints.viewportMainAxisExtent +
                              (_archiveInList ? extent : 0) +
                              widget.collapseExtent -
                              widget.padding.vertical -
                              _keys.length * extent,
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(height: widget.padding.bottom),
                ),
              ],
            );
          },
        ),
      ),
    );
    return PopScope<Object?>(
      canPop: !_controller.selecting,
      onPopInvokedWithResult: (didPop, _) {
        // A menu or a peek over the list closes itself.
        if (didPop || ChromeBackClaim.isHeldOn(ModalRoute.of(this.context))) {
          return;
        }
        _controller.back();
      },
      child: Stack(
        children: [
          Positioned.fill(child: list),
          if (widget.archivePull.pulls)
            Positioned(
              top: widget.padding.top,
              left: 0,
              right: 0,
              child: _pullBand(),
            ),
          if (lift != null)
            AnimatedBuilder(
              animation: _settle,
              builder: (context, row) => Positioned(
                left: 0,
                right: 0,
                top: _liftTop(lift),
                height: extent,
                child: row!,
              ),
              child: IgnorePointer(
                child: PhysicalModel(
                  color: tokens.background,
                  elevation: _liftElevation,
                  child: _rowOf(
                    context,
                    _data.chatOf(lift.chat.chat) ?? lift.chat,
                    now,
                    growth,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // The lifted row stands one point over the list, opaque.
  static const double _liftElevation = 1;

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

/// What a row's long press runs until the finger lifts: a peek, or a lifted
/// chat.
abstract interface class _RowHoldSession {
  void update(Offset global);
  void end();
}

final class _MenuHold implements _RowHoldSession {
  _MenuHold(this.menu);

  final ChromeMenuHandle menu;

  @override
  void update(Offset global) => menu.track(global);

  @override
  void end() => menu.release();
}

final class _PeekHold implements _RowHoldSession {
  _PeekHold(this.peek, this.view) {
    view._peeks++;
  }

  final PeekSession<Object> peek;
  final _ChatListViewState view;
  bool _ended = false;

  @override
  void update(Offset global) => peek.update(global);

  @override
  void end() {
    if (!_ended) {
      _ended = true;
      view._peeks--;
    }
    peek.end();
  }
}

final class _LiftSession implements _RowHoldSession {
  _LiftSession(this.view);

  final _ChatListViewState view;

  @override
  void update(Offset global) {
    if (view.mounted) view._moveLift(global);
  }

  @override
  void end() {
    if (view.mounted) view._endLift();
  }
}

/// The lifted row: its chat, and where it is drawn over the list.
final class _Lift {
  _Lift({
    required this.chat,
    required this.fingerStart,
    required this.topStart,
    required this.top,
  });

  final ChatSummary chat;
  final double fingerStart;
  final double topStart;
  double top;

  // Set as the lift ends: from where the row was dropped to its slot.
  double? settleFrom;
  double? settleTo;

  bool get settling => settleTo != null;
}

/// One press on the list's rows at a time: the first finger down on a row
/// owns the rows until it lifts, and a finger that comes down meanwhile on
/// any row hits nothing there (no tap, no long press). While [busy] (the
/// rows sliding to a new order) no row takes a press at all.
final class _RowPointerGate {
  _RowPointerGate({required this.busy});

  final bool Function() busy;
  int? _$owner;

  bool admits() => _$owner == null && !busy();

  void down(int pointer) => _$owner ??= pointer;

  void up(int pointer) {
    if (_$owner == pointer) _$owner = null;
  }
}

/// A row under the [gate]: it is hit only while the gate admits a press,
/// and tells the gate of the presses it takes.
class _RowPointerGateScope extends SingleChildRenderObjectWidget {
  const _RowPointerGateScope({required this.gate, required super.child});

  final _RowPointerGate gate;

  @override
  _RenderRowPointerGate createRenderObject(BuildContext context) =>
      _RenderRowPointerGate(gate);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRowPointerGate renderObject,
  ) => renderObject.gate = gate;
}

final class _RenderRowPointerGate extends RenderProxyBox {
  _RenderRowPointerGate(this.gate);

  _RowPointerGate gate;

  // Hit testing comes before each down is handed out, so a second finger
  // is turned away here, before any recognizer of the row sees it. The
  // first finger's later events follow its own hit path.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!gate.admits()) return false;
    return super.hitTest(result, position: position);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    switch (event) {
      case PointerDownEvent(:final pointer):
        gate.down(pointer);
      case PointerUpEvent(:final pointer) || PointerCancelEvent(:final pointer):
        gate.up(pointer);
      default:
        break;
    }
  }
}

/// A row's long press, in full: its start (with where on the row and the
/// row's top) goes to [onHold], which may open a peek or lift the chat;
/// the finger's moves and lift go to that session. Outside the row's cell,
/// so a host's own cell keeps it. Under the list's pointer [gate].
class _ChatListRowHold extends StatefulWidget {
  const _ChatListRowHold({
    required this.gate,
    required this.onHold,
    required this.child,
  });

  final _RowPointerGate gate;
  final _RowHoldSession? Function(
    LongPressStartDetails details,
    double width,
    double rowTop,
  )
  onHold;
  final Widget child;

  @override
  State<_ChatListRowHold> createState() => _ChatListRowHoldState();
}

class _ChatListRowHoldState extends State<_ChatListRowHold> {
  _RowHoldSession? _$peek;

  @override
  void dispose() {
    // The row went with the finger still down: the peek takes the lift, after
    // the frame, as nothing can be marked to build while the tree is taken
    // apart.
    if (_$peek case final peek?) {
      _$peek = null;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => peek.end())
        ..ensureVisualUpdate();
    }
    super.dispose();
  }

  void _onStart(LongPressStartDetails details) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    _$peek = widget.onHold(details, box.size.width, top);
  }

  void _onMove(LongPressMoveUpdateDetails details) =>
      _$peek?.update(details.globalPosition);

  void _onEnd(LongPressEndDetails details) {
    _$peek?.end();
    _$peek = null;
  }

  @override
  Widget build(BuildContext context) => _RowPointerGateScope(
    gate: widget.gate,
    child: RawGestureDetector(
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: PeekTiming.rowHold),
              (recognizer) => recognizer
                ..onLongPressStart = _onStart
                ..onLongPressMoveUpdate = _onMove
                ..onLongPressEnd = _onEnd,
            ),
      },
      child: widget.child,
    ),
  );
}
