import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatFilterCounter,
        ChatListDataSource,
        ChatListFilterTabsEdit,
        ChatListFilterTabsEditing,
        ChatListPages,
        ChatListScope,
        ChatListScope$Filter,
        ChatListScope$Folder;
import 'package:chat_ui/src/chat_list/chat_list_filter_tabs_style.dart';
import 'package:chat_ui/src/chat_list/chat_list_top_fade.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show ChatFilterId, ChatFilters, ChatSummary;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';
import 'package:swipe_pager/swipe_pager.dart';

/// What a folder tab's menu offers, each the host's command; a null one is
/// left out of the menu.
///
/// The menu of a tab (a long press, or a secondary click) holds, in order:
///
/// | Row | Shown | Runs |
/// | --- | --- | --- |
/// | Reorder | more than one folder, and the strip has an edit mode | the edit mode |
/// | Edit folder / Edit folders ("All chats") | [onEdit] | [onEdit] with the folder, or null for "All chats" |
/// | Mute all / Unmute all | a user folder with chats, [onMute] | [onMute] (unmute when every chat is muted) |
/// | Mark all as read | the tab counts unread chats, [onMarkRead] | [onMarkRead] |
/// | Delete (destructive) | a user folder, [onDelete] | the delete question, then [onDelete] |
@immutable
final class ChatListFilterTabActions {
  /// The menu's commands.
  const ChatListFilterTabActions({
    this.onEdit,
    this.onMuteAll,
    this.onMarkRead,
    this.onDelete,
  });

  /// Opens a folder's editor, or the folders' settings for null ("All
  /// chats").
  final ValueChanged<ChatFilterId?>? onEdit;

  /// Mutes ([mute]) or unmutes every chat of [chats], a folder's.
  final void Function(Set<ChatSummary> chats, {required bool mute})? onMuteAll;

  /// Reads every unread chat of a scope.
  final ValueChanged<ChatListScope>? onMarkRead;

  /// Deletes a folder, once the user confirmed.
  final ValueChanged<ChatFilterId>? onDelete;
}

/// The folder tabs over a chat list: "All chats" and the user's folders
/// ([ChatListPages.scopes]) on a strip, each with its count of unread chats
/// ([ChatFilterCounter]), and an indicator that follows the pager's
/// continuous position.
///
/// ## The look
///
/// [style] says how the strip looks: its height and glass, a tab's sizes,
/// the indicator's shape and place, the counters; null is the platform's
/// ([ChatListFilterTabsStyle.forPlatform]). The colours are the theme's
/// [ChatListTokens]. When all the tabs fit, the spare width goes where the
/// style says; else the strip scrolls and "All chats" reads "All", with the
/// shown tab kept clear of the ends
/// ([ChromeFilterTabsTiming.keepVisibleOvershoot]).
///
/// ## Following the pager
///
/// The titles' colours and the indicator's place and width go linearly
/// between two tabs by the pager's position; one factor drives all of them.
/// A slide to a tab further away goes straight there: the tabs between never
/// light.
///
/// ## A tap
///
/// A tap on another tab shows its page ([ChatListPages.select]); the pager
/// slides there. Taps are refused while the pager slides or settles (the
/// input guard), and in the edit mode. A tap on the tab shown scrolls its
/// list to the top. What a tab draws under a press or the mouse is the style's
/// ([ChatListFilterTabsStyle.press]); nothing on a phone.
///
/// ## Counters
///
/// A tab's counter is a [ChromeCounterBadge] with the
/// [ChromeCounterMotion.tab] roll, after the title. It counts the list as
/// shown (the data source's chats, the user's changes in), recounted as they
/// change.
///
/// ## The menu and the edit mode
///
/// A long press on a tab, or a secondary click, opens its menu
/// ([actions], [menuLook]); it is felt once, one menu at a time, and
/// refused while chats are selected or in the edit mode. "Reorder" starts
/// the edit mode ([editing]): the tabs wiggle, each user folder shows a
/// remove mark in place of its counter (a tap asks the delete question),
/// and a held tab moves among the others as the finger passes their
/// middles. "All chats" stays first. The host ends the mode (its "Done",
/// a back) with [ChatListFilterTabsEditing.finish].
///
/// ## Showing
///
/// The strip shows while there is more than one page
/// ([ChatListPages.paged]); it comes and goes over
/// [ChromeFilterTabsTiming.visibility] (alpha, and a scale from
/// [ChromeFilterTabsTiming.hiddenScale]), and takes no room once gone. A
/// host that lays more out by it drives it itself ([visibility]).
///
/// ## Over the rows
///
/// The rows scroll under the strip. Behind it the strip draws the list's
/// background as its style's [ChatListTabsBackdrop] says, coming and going
/// with the strip; a host that draws one of its own behind the strip and
/// what is under it turns it off ([drawsBackdrop]).
///
/// Wants a `ChromeThemeScope`, a `ChromeStringsScope` and a
/// `ChromeTextRoot` above it.
class ChatListFilterTabs extends StatefulWidget {
  /// The tabs of [pages], following [pager], counting [dataSource]'s
  /// chats.
  const ChatListFilterTabs({
    required this.pages,
    required this.pager,
    required this.dataSource,
    this.counter = const ChatFilterCounter(),
    this.editing,
    this.actions = const ChatListFilterTabActions(),
    this.menuLook = const GlassMenuLook(),
    this.style,
    this.visibility,
    this.drawsBackdrop = true,
    super.key,
  });

  /// The key of the backdrop behind the tabs, for a test to find.
  static const Key backdropKey = ValueKey<String>(
    'chat-list-filter-tabs-backdrop',
  );

  /// The largest text scale the titles follow: the pill keeps its height, and
  /// larger words would not stand in it. The counters keep their size.
  static const double maxTextScale = 1.3;

  /// The remove mark's half extent and stroke in the edit mode.
  static const double removeHalf = 3;

  /// The remove mark's stroke width.
  static const double removeStroke = 1.5;

  /// The key of the tab of [scope], for a test to tap.
  static ValueKey<String> tabKey(ChatListScope scope) =>
      ValueKey<String>('chat-list-tab-$scope');

  /// The key of [id]'s remove mark in the edit mode.
  static ValueKey<String> removeKey(ChatFilterId id) =>
      ValueKey<String>('chat-list-tab-remove-${id.value}');

  /// The pages: their scopes, the one shown, their controllers.
  final ChatListPages pages;

  /// The pager the indicator follows; the strip refuses taps while it
  /// moves by itself.
  final SwipePagerController pager;

  /// The chats the counters count and the filters the titles name.
  final ChatListDataSource dataSource;

  /// How a tab counts its unread chats.
  final ChatFilterCounter counter;

  /// The edit mode; null for a strip without one (no "Reorder").
  final ChatListFilterTabsEditing? editing;

  /// The menu's commands.
  final ChatListFilterTabActions actions;

  /// The menu's look.
  final ChromeMenuLook menuLook;

  /// The strip's look; null for the platform's.
  final ChatListFilterTabsStyle? style;

  /// How much of the strip is there, 0 to 1, as the host moves it; null has
  /// the strip follow [ChatListPages.paged] by itself.
  final Animation<double>? visibility;

  /// Whether the strip draws its style's backdrop.
  final bool drawsBackdrop;

  @override
  State<ChatListFilterTabs> createState() => _ChatListFilterTabsState();
}

class _ChatListFilterTabsState extends State<ChatListFilterTabs>
    with TickerProviderStateMixin {
  late final ValueNotifier<_TabsAt> _position = ValueNotifier(
    _TabsAt.position(widget.pager.position),
  );

  // The slide to a tab further away than the next one, which passes the
  // tabs between.
  (int from, int to)? _leap;
  final ScrollController _strip = ScrollController();
  late final AnimationController _shown = AnimationController(
    vsync: this,
    value: widget.pages.paged ? 1 : 0,
  );
  late final AnimationController _edit = AnimationController(
    vsync: this,
    value: (widget.editing?.editing ?? false) ? 1 : 0,
  );

  // The edit mode's wiggle: the time since it started.
  late final Ticker _wiggle = createTicker(_onWiggle);
  final ValueNotifier<Duration> _wiggleTime = ValueNotifier(Duration.zero);

  Map<ChatListScope, int> _counts = const {};
  ChromeMenuHandle? _menu;
  ChromeMotionSpeed _speed = ChromeMotionSpeed.normal;

  // The tabs as last laid out: their bounds in the strip.
  List<_TabSlot> _slots = const [];

  ChatListPages get _pages => widget.pages;
  ChatListFilterTabsStyle get _style =>
      widget.style ??
      ChatListFilterTabsStyle.forPlatform(defaultTargetPlatform);
  ChatListFilterTabsEdit? get _editState => widget.editing?.edit;

  @override
  void initState() {
    super.initState();
    _follow();
    _recount();
    if (_editState != null) unawaited(_wiggle.start());
  }

  void _follow() {
    widget.pager.addPositionListener(_onPosition);
    widget.dataSource
      ..addChatsListener(_onChats)
      ..addFiltersListener(_onFilters);
    _pages
      ..addCurrentListener(_onCurrent)
      ..addScopesListener(_onScopes);
    widget.editing?.addEditListener(_onEdit);
  }

  void _unfollow(ChatListFilterTabs old) {
    old.pager.removePositionListener(_onPosition);
    old.dataSource
      ..removeChatsListener(_onChats)
      ..removeFiltersListener(_onFilters);
    old.pages
      ..removeCurrentListener(_onCurrent)
      ..removeScopesListener(_onScopes);
    old.editing?.removeEditListener(_onEdit);
  }

  @override
  void didUpdateWidget(ChatListFilterTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.pager, widget.pager) ||
        !identical(oldWidget.dataSource, widget.dataSource) ||
        !identical(oldWidget.pages, widget.pages) ||
        !identical(oldWidget.editing, widget.editing)) {
      _unfollow(oldWidget);
      _follow();
      _leap = null;
      _position.value = _TabsAt.position(widget.pager.position);
      _recount();
    } else if (oldWidget.counter != widget.counter) {
      _recount();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speed = ChromeMotionScope.of(context).speed;
    _shown.duration = _speed.scale(ChromeFilterTabsTiming.visibility.duration);
    _edit.duration = _speed.scale(ChromeFilterTabsTiming.edit.duration);
  }

  @override
  void dispose() {
    _menu?.close();
    _unfollow(widget);
    _wiggle.dispose();
    _wiggleTime.dispose();
    _edit.dispose();
    _shown.dispose();
    _strip.dispose();
    _position.dispose();
    super.dispose();
  }

  // --- Following ------------------------------------------------------------

  // The pager's position, for the indicator and the titles' colours.
  void _onPosition(double position) {
    if (!mounted) return;
    if (_leap case (final from, final to)) {
      if (widget.pager.isSettling && position != to) {
        _position.value = _TabsAt(from, to, (position - from) / (to - from));
        return;
      }
      _leap = null;
    }
    _position.value = _TabsAt.position(position);
  }

  void _onChats(List<ChatSummary> _) => _recount();

  void _onFilters(ChatFilters _) => _recount();

  void _onScopes(List<ChatListScope> _) {
    widget.editing?.sync(_filterIds);
    if (_pages.paged) {
      unawaited(
        _shown.animateTo(1, curve: ChromeFilterTabsTiming.visibility.curve),
      );
    } else {
      unawaited(
        _shown.animateBack(0, curve: ChromeFilterTabsTiming.visibility.curve),
      );
    }
    _recount();
  }

  void _onCurrent(ChatListScope _) {
    final from = _position.value.nearest;
    final to = _pages.index;
    _leap = (to - from).abs() > 1 ? (from, to) : null;
    if (mounted) setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  void _onEdit(ChatListFilterTabsEdit? edit) {
    if (!mounted) return;
    if (edit != null && !_wiggle.isActive) {
      unawaited(_wiggle.start());
      unawaited(_edit.forward());
    } else if (edit == null) {
      _wiggle.stop();
      _wiggleTime.value = Duration.zero;
      unawaited(_edit.reverse());
    }
    setState(() {});
  }

  // The wiggle's clock.
  void _onWiggle(Duration elapsed) {
    if (!mounted) return;
    _wiggleTime.value = elapsed;
  }

  void _recount() {
    final chats = widget.dataSource.chats;
    final filters = widget.dataSource.filters;
    final counts = {
      for (final scope in _pages.scopes)
        scope: widget.counter.count(scope, chats, filters: filters),
    };
    if (!mounted) {
      _counts = counts;
      return;
    }
    setState(() => _counts = counts);
  }

  List<ChatFilterId> get _filterIds => [
    for (final scope in _pages.scopes)
      if (scope case ChatListScope$Filter(:final id)) id,
  ];

  // The pages in the order the strip shows them: the edit's order while
  // editing.
  List<ChatListScope> get _shownScopes {
    final edit = _editState;
    if (edit == null) return _pages.scopes;
    return [
      _pages.first,
      for (final id in edit.order) ChatListScope.filter(id),
    ];
  }

  // --- Commands -------------------------------------------------------------

  // A tap on the tab at [index] of [_shownScopes].
  void _onTap(ChatListScope scope) {
    if (_editState != null) return;
    // The input guard: one switch per slide.
    if (widget.pager.isSettling || widget.pager.isDragging) return;
    if (scope == _pages.current) {
      _pages.controller.scrollToTop();
      return;
    }
    _pages.select(scope);
  }

  // Keeps the shown tab in view: one past an end of the strip, or close to
  // it, comes in with the overshoot, so the next one peeks.
  void _reveal() {
    if (!mounted || !_strip.hasClients) return;
    final index = _shownScopes.indexOf(_pages.current);
    if (index < 0 || index >= _slots.length) return;
    final slot = _slots[index];
    final padding = _style.listPadding;
    final view = _strip.position.viewportDimension;
    final left = slot.left + padding - _strip.offset;
    final right = slot.right + padding - _strip.offset;
    const over = ChromeFilterTabsTiming.keepVisibleOvershoot;
    const edge = ChromeFilterTabsTiming.keepVisibleEdge;
    final double target;
    if (left < edge) {
      target = _strip.offset + left - over;
    } else if (right > view - edge) {
      target = _strip.offset + right - view + over;
    } else {
      return;
    }
    final to = target.clamp(0.0, _strip.position.maxScrollExtent);
    if (to == _strip.offset) return;
    final spec = ChromeFilterTabsTiming.keepVisible.withSpeed(_speed);
    if (spec.duration == Duration.zero) {
      _strip.jumpTo(to);
    } else {
      unawaited(
        _strip.animateTo(to, duration: spec.duration, curve: spec.curve),
      );
    }
  }

  ChromeMenuHandle? _openMenu(
    BuildContext tab,
    ChatListScope scope, {
    required bool byHold,
  }) {
    if (_menu != null ||
        _editState != null ||
        _pages.controller.selecting ||
        !mounted) {
      return null;
    }
    final box = tab.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final strings = ChromeStringsScope.chatListOf(context).folders;
    final actions = widget.actions;
    final id = switch (scope) {
      ChatListScope$Filter(:final id) => id,
      ChatListScope$Folder() => null,
    };
    final chats = widget.dataSource.chatsOf(scope);
    final unread = _counts[scope] ?? 0;
    final editing = widget.editing;
    final onEdit = actions.onEdit;
    final onMuteAll = actions.onMuteAll;
    final onMarkRead = actions.onMarkRead;
    final onDelete = actions.onDelete;
    final allMuted = chats.isNotEmpty && chats.every((chat) => chat.muted);
    final entries = [
      if (editing != null && _filterIds.length > 1)
        ChromeMenuEntry.action(
          id: 'tab-reorder',
          icon: const ChromeIcon(ChromeIconId.reorder),
          label: strings.reorder,
          onSelected: () => editing.enter(_filterIds),
        ),
      if (onEdit != null)
        ChromeMenuEntry.action(
          id: 'tab-edit',
          icon: const ChromeIcon(ChromeIconId.edit),
          label: id == null ? strings.editFolders : strings.editFolder,
          onSelected: () => onEdit(id),
        ),
      if (onMuteAll != null && id != null && chats.isNotEmpty)
        ChromeMenuEntry.action(
          id: 'tab-mute',
          icon: ChromeIcon(allMuted ? ChromeIconId.unmute : ChromeIconId.mute),
          label: allMuted ? strings.unmuteAll : strings.muteAll,
          onSelected: () => onMuteAll({...chats}, mute: !allMuted),
        ),
      if (onMarkRead != null && unread > 0)
        ChromeMenuEntry.action(
          id: 'tab-read',
          icon: const ChromeIcon(ChromeIconId.markRead),
          label: strings.markAllAsRead,
          onSelected: () => onMarkRead(scope),
        ),
      if (onDelete != null && id != null)
        ChromeMenuEntry.action(
          id: 'tab-delete',
          icon: const ChromeIcon(ChromeIconId.delete),
          label: strings.delete,
          destructive: true,
          onSelected: () => unawaited(_askDelete(id)),
        ),
    ];
    if (entries.isEmpty) return null;
    final handle = _menu = ChromeMenu.show(
      context,
      anchor: anchor,
      look: widget.menuLook,
      byHold: byHold,
      entries: entries,
    );
    unawaited(
      handle.closed.then((_) {
        if (identical(_menu, handle)) _menu = null;
      }),
    );
    return handle;
  }

  bool _asking = false;

  // The delete question, then the host's delete; one question at a time.
  Future<void> _askDelete(ChatFilterId id) async {
    final onDelete = widget.actions.onDelete;
    if (onDelete == null || _asking) return;
    final strings = ChromeStringsScope.chatListOf(context);
    _asking = true;
    final confirmed = await ChromeAlert.show(
      context,
      title: strings.folders.deleteTitle,
      message: strings.folders.deleteQuestion,
      confirm: strings.folders.delete,
      cancel: strings.actions.cancel,
    );
    _asking = false;
    if (confirmed ?? false) onDelete(id);
  }

  // --- The held tab in the edit mode ----------------------------------------

  void _onDragMove(Offset global) {
    final editing = widget.editing;
    final edit = editing?.edit;
    if (editing == null || edit == null || edit.dragged == null) return;
    final box = context.findRenderObject();
    if (box is! RenderBox) return;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final local = box.globalToLocal(global);
    // In the strip's own coordinates, as the slots are laid out.
    final x =
        local.dx - _style.insets.left - _style.listPadding + _strip.offset;
    final total = _slots.isEmpty ? 0.0 : _slots.last.right;
    final along = rtl ? total - x : x;
    // The filters' slots: past "All chats".
    var index = 0;
    for (var i = 1; i < _slots.length; i++) {
      if (along > _slots[i].middle) index = i - 1;
    }
    editing.moveTo(index);
  }

  // --- Layout ---------------------------------------------------------------

  String _titleOf(
    ChatListScope scope,
    ChatListFolderStrings strings,
    bool all,
  ) => switch (scope) {
    ChatListScope$Folder() => all ? strings.all : strings.allChats,
    ChatListScope$Filter(:final id) =>
      widget.dataSource.filters.byId(id)?.title ?? '',
  };

  double _widthOf(
    String text,
    TextStyle style, [
    TextScaler scaler = TextScaler.noScaling,
  ]) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  // The content of a tab: its title, then its counter (or the remove
  // mark) with the gap, less two: the counter's room overlaps the gap.
  double _contentOf({
    required double title,
    required int count,
    required bool removable,
    required double edit,
    required TextStyle digits,
  }) {
    final style = _style;
    final counter = count > 0
        ? math.max(style.counterMinText, _widthOf('$count', digits)) +
              style.counterPadding * 2
        : 0.0;
    final mark = removable
        ? lerpDouble(counter, style.counterHeight, edit)!
        : counter;
    final width = mark > 0 ? title + mark + style.counterGap - 2 : title;
    return math.max(style.minContent, width);
  }

  List<_TabSlot> _layout({
    required List<ChatListScope> scopes,
    required double available,
    required TextStyle title,
    required TextScaler scaler,
    required TextStyle digits,
    required ChatListFolderStrings strings,
    required double edit,
  }) {
    List<_TabSlot> measure({required bool all}) {
      var left = 0.0;
      return [
        for (final scope in scopes)
          () {
            final text = _titleOf(scope, strings, all);
            final titleWidth = _widthOf(text, title, scaler);
            final content = _contentOf(
              title: titleWidth,
              count: _counts[scope] ?? 0,
              removable: _isFilter(scope) && edit > 0,
              edit: edit,
              digits: digits,
            );
            final slot = _TabSlot(
              scope: scope,
              title: text,
              titleWidth: titleWidth,
              content: content,
              left: left,
              width: content + _style.tabPadding,
            );
            left = slot.right;
            return slot;
          }(),
      ];
    }

    var slots = measure(all: false);
    var total = slots.isEmpty ? 0.0 : slots.last.right;
    if (total > available) {
      slots = measure(all: true);
      total = slots.isEmpty ? 0.0 : slots.last.right;
    }
    if (total >= available || slots.isEmpty) return slots;
    // They fit: the spare width goes where the style says.
    final extra = (available - total) / slots.length;
    final even = available / slots.length;
    var left = 0.0;
    return [
      for (final slot in slots)
        () {
          final laid = slot.copyWith(
            left: left,
            width: switch (_style.spare) {
              ChatListTabsSpare.split => slot.width + extra,
              ChatListTabsSpare.equal => even,
              ChatListTabsSpare.leave => slot.width,
            },
          );
          left = laid.right;
          return laid;
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    final strings = ChromeStringsScope.chatListOf(context);
    final base = ChromeTypography.of(context);
    final style = _style;
    final title = base.copyWith(
      fontSize: style.titleSize,
      fontWeight: style.titleWeight,
      height: 1,
    );
    final digits = base.copyWith(
      fontSize: style.counterTextSize,
      fontWeight: FontWeight.w500,
      color: switch (style.ink) {
        ChatListTabsInk.accent => tokens.onTabCounter,
        ChatListTabsInk.plain => tokens.onBadge,
      },
      height: 1,
    );
    final visibility = widget.visibility ?? _shown;
    final strip = LayoutBuilder(
      builder: (context, constraints) => AnimatedBuilder(
        animation: _edit,
        builder: (context, _) => _buildStrip(
          context,
          constraints,
          tokens: tokens,
          strings: strings.folders,
          unread: strings.unread,
          title: title,
          digits: digits,
        ),
      ),
    );
    return AnimatedBuilder(
      animation: visibility,
      builder: (context, child) {
        final t = visibility.value;
        if (t == 0) return const SizedBox.shrink();
        return SizedBox(
          height: style.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (widget.drawsBackdrop &&
                  style.backdrop != ChatListTabsBackdrop.none)
                Positioned(
                  key: ChatListFilterTabs.backdropKey,
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Opacity(
                    opacity: t,
                    child: switch (style.backdrop) {
                      ChatListTabsBackdrop.solid => SizedBox(
                        height: style.height,
                        child: ColoredBox(color: tokens.background),
                      ),
                      _ => ChatListTopFade(
                        color: tokens.background,
                        solid: style.insets.top.ceilToDouble(),
                        height:
                            style.height - style.insets.vertical.ceilToDouble(),
                      ),
                    },
                  ),
                ),
              Positioned.fill(
                child: Transform.scale(
                  scale: lerpDouble(ChromeFilterTabsTiming.hiddenScale, 1, t),
                  child: Padding(
                    padding: style.insets,
                    child: switch (style.material) {
                      final material? => GlassSurface(
                        material: material,
                        cornerRadius: style.cornerRadius,
                        opacity: t,
                        child: child!,
                      ),
                      null => Opacity(opacity: t, child: child),
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
      child: strip,
    );
  }

  Widget _buildStrip(
    BuildContext context,
    BoxConstraints constraints, {
    required ChatListTokens tokens,
    required ChatListFolderStrings strings,
    required String Function(int count) unread,
    required TextStyle title,
    required TextStyle digits,
  }) {
    final style = _style;
    final inner = style.listPadding;
    final available = math.max<double>(0, constraints.maxWidth - inner * 2);
    final scopes = _shownScopes;
    final edit = _edit.value;
    final scaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: ChatListFilterTabs.maxTextScale);
    final slots = _slots = _layout(
      scopes: scopes,
      available: available,
      title: title,
      scaler: scaler,
      digits: digits,
      strings: strings,
      edit: edit,
    );
    final total = slots.isEmpty ? 0.0 : slots.last.right;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final order = [for (final scope in _pages.scopes) scope];
    final dragged = _editState?.dragged;
    final indicator = Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _IndicatorPainter(
            position: _position,
            slots: slots,
            pageOf: order.indexOf,
            style: style,
            color: switch (style.ink) {
              ChatListTabsInk.accent => tokens.tabLine,
              ChatListTabsInk.plain => tokens.title,
            }.withValues(alpha: style.indicatorOpacity),
            rtl: rtl,
            total: total,
          ),
        ),
      ),
    );
    return ClipRRect(
      clipper: _TabsClip(style),
      child: SingleChildScrollView(
        controller: _strip,
        scrollDirection: Axis.horizontal,
        physics: total > available
            ? const ClampingScrollPhysics()
            : const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: inner),
        child: SizedBox(
          width: math.max(total, available),
          height: constraints.maxHeight,
          child: Stack(
            children: [
              if (!style.indicatorOver) indicator,
              for (final (i, slot) in slots.indexed)
                Positioned(
                  key: ChatListFilterTabs.tabKey(slot.scope),
                  left: rtl ? total - slot.right : slot.left,
                  width: slot.width,
                  top: 0,
                  bottom: 0,
                  child: _Tab(
                    slot: slot,
                    page: order.indexOf(slot.scope),
                    parity: i.isOdd,
                    position: _position,
                    count: _counts[slot.scope] ?? 0,
                    shown: slot.scope == _pages.current,
                    edit: edit,
                    lifted: switch (slot.scope) {
                      ChatListScope$Filter(:final id) => id == dragged,
                      ChatListScope$Folder() => false,
                    },
                    wiggle: _wiggleTime,
                    tokens: tokens,
                    style: style,
                    title: title,
                    scaler: scaler,
                    digits: digits,
                    semanticsLabel: switch (_counts[slot.scope] ?? 0) {
                      0 => slot.title,
                      final count => '${slot.title}, ${unread(count)}',
                    },
                    removeLabel: strings.remove,
                    onTap: () => _onTap(slot.scope),
                    onRemove: switch (slot.scope) {
                      ChatListScope$Filter(:final id)
                          when widget.actions.onDelete != null =>
                        () => unawaited(_askDelete(id)),
                      _ => null,
                    },
                    onHold: (tab) {
                      if (_editState case final edit?) {
                        if (slot.scope case ChatListScope$Filter(
                          :final id,
                        ) when edit.order.contains(id)) {
                          if (widget.editing?.lift(id) ?? false) {
                            ChromeCues.play(ChromeMoment.rowLifted);
                          }
                        }
                        return;
                      }
                      _openMenu(tab, slot.scope, byHold: true);
                    },
                    onHoldMove: _onDragMove,
                    onHoldEnd: () => widget.editing?.drop(),
                    onSecondaryTap: (tab) =>
                        _openMenu(tab, slot.scope, byHold: false),
                  ),
                ),
              if (style.indicatorOver) indicator,
            ],
          ),
        ),
      ),
    );
  }
}

// Where the pager is between two pages: [fraction] of the way from [from]
// to [to].
@immutable
final class _TabsAt {
  const _TabsAt(this.from, this.to, this.fraction);

  // The pager's continuous [position], between two pages side by side.
  factory _TabsAt.position(double position) {
    final from = position.floor();
    return _TabsAt(from, position.ceil(), position - from);
  }

  final int from;
  final int to;
  final double fraction;

  int get nearest => fraction < 0.5 ? from : to;

  // How much [page] is the shown one.
  double shownOf(int page) {
    if (from == to) return page == from ? 1 : 0;
    if (page == from) return (1 - fraction).clamp(0.0, 1.0);
    if (page == to) return fraction.clamp(0.0, 1.0);
    return 0;
  }

  @override
  bool operator ==(Object other) =>
      other is _TabsAt &&
      other.from == from &&
      other.to == to &&
      other.fraction == fraction;

  @override
  int get hashCode => Object.hash(from, to, fraction);
}

// What the tabs are cut off by as they scroll: the glass's shape, in from
// its edge.
class _TabsClip extends CustomClipper<RRect> {
  const _TabsClip(this.style);

  final ChatListFilterTabsStyle style;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(
    (Offset.zero & size).deflate(style.clipInset),
    Radius.circular(style.clipRadius),
  );

  @override
  bool shouldReclip(_TabsClip oldClipper) => oldClipper.style != style;
}

// One tab's place in the strip, in the strip's own left-to-right
// coordinates.
@immutable
final class _TabSlot {
  const _TabSlot({
    required this.scope,
    required this.title,
    required this.titleWidth,
    required this.content,
    required this.left,
    required this.width,
  });

  final ChatListScope scope;
  final String title;
  final double titleWidth;
  final double content;
  final double left;
  final double width;

  double get right => left + width;
  double get middle => left + width / 2;

  _TabSlot copyWith({required double left, required double width}) => _TabSlot(
    scope: scope,
    title: title,
    titleWidth: titleWidth,
    content: content,
    left: left,
    width: width,
  );
}

// The indicator of the tab the pager shows, moving and stretching linearly
// toward the one it goes to.
class _IndicatorPainter extends CustomPainter {
  _IndicatorPainter({
    required this.position,
    required this.slots,
    required this.pageOf,
    required this.style,
    required this.color,
    required this.rtl,
    required this.total,
  }) : super(repaint: position);

  final ValueNotifier<_TabsAt> position;
  final List<_TabSlot> slots;
  final int Function(ChatListScope scope) pageOf;
  final ChatListFilterTabsStyle style;
  final Color color;
  final bool rtl;
  final double total;

  @override
  void paint(Canvas canvas, Size size) {
    if (slots.isEmpty) return;
    // The slots by their page: the edit's order may differ from the
    // pages' while editing.
    final byPage = {for (final slot in slots) pageOf(slot.scope): slot};
    final at = position.value;
    final last = byPage.length - 1;
    final from = byPage[at.from.clamp(0, last)];
    final to = byPage[at.to.clamp(0, last)] ?? from;
    if (from == null || to == null) return;
    final f = at.fraction.clamp(0.0, 1.0);
    final left = lerpDouble(from.left, to.left, f)!;
    final width = lerpDouble(from.width, to.width, f)!;
    final start = rtl ? total - left - width : left;
    final rect = style.indicatorAlignment.inscribe(
      Size(
        math.max(0, width - style.indicatorInset * 2),
        style.indicatorHeight,
      ),
      Rect.fromLTWH(start, 0, width, size.height),
    );
    final radius = Radius.circular(style.indicatorRadius);
    final line = style.indicatorAlignment.y == 1;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        rect,
        topLeft: radius,
        topRight: radius,
        bottomLeft: line ? Radius.zero : radius,
        bottomRight: line ? Radius.zero : radius,
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_IndicatorPainter old) =>
      old.color != color ||
      old.style != style ||
      old.rtl != rtl ||
      old.total != total ||
      !identical(old.slots, slots);
}

// One tab: its title in the colour the pager's position gives it, its
// counter (or, editing, its remove mark), its wiggle while editing.
class _Tab extends StatelessWidget {
  const _Tab({
    required this.slot,
    required this.page,
    required this.parity,
    required this.position,
    required this.count,
    required this.shown,
    required this.edit,
    required this.lifted,
    required this.wiggle,
    required this.tokens,
    required this.style,
    required this.title,
    required this.scaler,
    required this.digits,
    required this.semanticsLabel,
    required this.removeLabel,
    required this.onTap,
    required this.onRemove,
    required this.onHold,
    required this.onHoldMove,
    required this.onHoldEnd,
    required this.onSecondaryTap,
  });

  final _TabSlot slot;
  final int page;
  final bool parity;
  final ValueNotifier<_TabsAt> position;
  final int count;
  final bool shown;
  final double edit;
  final bool lifted;
  final ValueNotifier<Duration> wiggle;
  final ChatListTokens tokens;
  final ChatListFilterTabsStyle style;
  final TextStyle title;
  final TextScaler scaler;
  final TextStyle digits;
  final String semanticsLabel;
  final String removeLabel;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final void Function(BuildContext tab) onHold;
  final ValueChanged<Offset> onHoldMove;
  final VoidCallback onHoldEnd;
  final void Function(BuildContext tab) onSecondaryTap;

  bool get _hovers => style.press == ChatListTabsPress.hover;

  bool get _pressFills => style.indicatorAlignment.y == 1;

  @override
  Widget build(BuildContext context) {
    final removable = _isFilter(slot.scope) && onRemove != null;
    final content = ValueListenableBuilder<_TabsAt>(
      valueListenable: position,
      builder: (context, at, _) {
        final (color, fill) = switch (style.ink) {
          ChatListTabsInk.accent => () {
            final color = Color.lerp(
              tokens.tabInactive,
              tokens.tabActive,
              at.shownOf(page),
            )!;
            return (color, color);
          }(),
          ChatListTabsInk.plain => (tokens.title, tokens.badge),
        };
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              slot.title,
              maxLines: 1,
              softWrap: false,
              textScaler: scaler,
              style: title.copyWith(color: color),
            ),
            if (count > 0 || (removable && edit > 0)) ...[
              SizedBox(width: style.counterGap),
              _CounterOrRemove(
                count: count,
                style: style,
                fill: fill,
                digits: digits,
                edit: removable ? edit : 0,
                mark: digits.color!,
                removeLabel: removeLabel,
                onRemove: removable ? onRemove : null,
                id: switch (slot.scope) {
                  ChatListScope$Filter(:final id) => id,
                  ChatListScope$Folder() => null,
                },
              ),
            ],
          ],
        );
      },
    );
    final wiggling = ValueListenableBuilder<Duration>(
      valueListenable: wiggle,
      builder: (context, time, child) {
        if (edit == 0 || !_isFilter(slot.scope)) return child!;
        final sign = parity ? -1.0 : 1.0;
        final half = ChromeFilterTabsTiming.wiggleHalf.inMicroseconds;
        final phase = (time.inMicroseconds % (half * 2)) / half;
        // There and back over two halves.
        final t = (phase <= 1 ? phase : 2 - phase) * edit * sign;
        final s = math.sin((t + (parity ? 1 : 0)) * math.pi * 2.5);
        final a = time.inMicroseconds / 400000 * math.pi * sign;
        const drift = ChromeFilterTabsTiming.wiggleDrift;
        return Transform.translate(
          offset: Offset(
            math.cos(a) * drift * sign * edit,
            math.sin(a) * -drift * edit,
          ),
          child: Transform.rotate(
            angle: ChromeFilterTabsTiming.wiggleDegrees * s * math.pi / 180,
            child: child,
          ),
        );
      },
      child: Center(
        child: Transform.scale(scale: lifted ? 1.08 : 1, child: content),
      ),
    );
    return Semantics(
      button: true,
      selected: shown,
      label: semanticsLabel,
      excludeSemantics: !removable || edit == 0,
      child: Builder(
        builder: (tab) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onLongPressStart: (_) => onHold(tab),
          onLongPressMoveUpdate: (details) =>
              onHoldMove(details.globalPosition),
          onLongPressEnd: (_) => onHoldEnd(),
          onLongPressCancel: onHoldEnd,
          onSecondaryTapUp: (_) => onSecondaryTap(tab),
          child: Stack(
            children: [
              // The press, in the indicator's shape (the whole tab's over a
              // line); the detector above takes the tap.
              if (style.press != ChatListTabsPress.none)
                Positioned.fill(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: _pressFills
                            ? 0
                            : math.max(0, style.indicatorInset),
                      ),
                      child: ChromeInk(
                        // Only the pointer's ink has a hover fill.
                        kind: _hovers ? ChromeInkKind.pointer : null,
                        color: _hovers
                            ? const Color(0x00000000)
                            : tokens.tabPressed,
                        hoverColor: _hovers ? tokens.tabPressed : null,
                        onTap: null,
                        yieldsTap: true,
                        borderRadius: BorderRadius.circular(
                          _pressFills ? 0 : style.indicatorRadius,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          height: _pressFills
                              ? double.infinity
                              : style.indicatorHeight,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !(removable && edit > 0),
                  child: wiggling,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// A tab's counter, which turns into the remove mark as the edit mode
// comes ([edit] from 0 to 1): the pill's width goes to a circle, the
// digits fade and the "×" fades in.
class _CounterOrRemove extends StatelessWidget {
  const _CounterOrRemove({
    required this.count,
    required this.style,
    required this.fill,
    required this.digits,
    required this.edit,
    required this.mark,
    required this.removeLabel,
    required this.onRemove,
    required this.id,
  });

  final int count;
  final ChatListFilterTabsStyle style;
  final Color fill;
  final TextStyle digits;
  final double edit;
  final Color mark;
  final String removeLabel;
  final VoidCallback? onRemove;
  final ChatFilterId? id;

  @override
  Widget build(BuildContext context) {
    final counter = ChromeCounterBadge(
      count: count,
      fill: fill,
      textStyle: digits,
      height: style.counterHeight,
      padding: style.counterPadding,
      minTextWidth: style.counterMinText,
      motion: ChromeCounterMotion.tab,
      anchor: ChromeCounterAnchor.start,
    );
    if (edit == 0) return counter;
    final side = style.counterHeight;
    final remove = Semantics(
      button: true,
      label: removeLabel,
      child: GestureDetector(
        key: switch (id) {
          final id? => ChatListFilterTabs.removeKey(id),
          null => null,
        },
        behavior: HitTestBehavior.opaque,
        onTap: edit == 1 ? onRemove : null,
        child: SizedBox.square(
          dimension: side,
          child: DecoratedBox(
            decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
            child: CustomPaint(
              painter: ChromeCrossPainter(
                mark,
                extent: ChatListFilterTabs.removeHalf * 2,
                strokeWidth: ChatListFilterTabs.removeStroke,
              ),
            ),
          ),
        ),
      ),
    );
    if (edit == 1) return remove;
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        Opacity(opacity: 1 - edit, child: counter),
        Opacity(opacity: edit, child: remove),
      ],
    );
  }
}

// Whether [scope] is a user folder's (it moves and is removed in the edit
// mode; "All chats" does neither).
bool _isFilter(ChatListScope scope) => switch (scope) {
  ChatListScope$Filter() => true,
  ChatListScope$Folder() => false,
};
