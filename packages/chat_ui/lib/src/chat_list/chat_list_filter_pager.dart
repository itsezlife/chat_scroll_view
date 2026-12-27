import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatListController,
        ChatListFilterTabsEdit,
        ChatListFilterTabsEditing,
        ChatListPages,
        ChatListScope,
        ChatListSwipePolicy,
        ChatSwipeActionOf,
        ChatSwipePlace;
import 'package:chat_ui/src/chat_list/chat_list_filter_tabs_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:swipe_pager/swipe_pager.dart';

/// Builds the list of one page of a [ChatListFilterPager]: [scope]'s chats
/// under its own [controller] (typically a `ChatListView`).
typedef ChatListPageBuilder =
    Widget Function(
      BuildContext context,
      ChatListScope scope,
      ChatListController controller,
    );

/// The chat list paged between folders: one list per page of [pages]
/// ("All chats" and the user's folders), side by side in a [SwipePager]
/// with the pager's own claim and settle, each over its own controller (so
/// each keeps its offset, its selection and its swipe).
///
/// ## Following the pages
///
/// A swipe that settles on a page shows it ([ChatListPages.selectAt]); a
/// page shown another way (a tab's tap, a back, a key) slides in over
/// [slide]. A page kept off screen is the two most
/// recent ([SwipePagerKeepAlive.recent]).
///
/// ## Who takes the horizontal drag
///
/// The row swipe and the pager exclude each other
/// ([ChatSwipeActionOf.pagerSwipes] over the shown page's controller's
/// swipe action under [swipePolicy]): with "change folder" (or no action)
/// every page pages, with "archive" the user's folders page and "All
/// chats" swipes its rows, and with pin, read, mute or delete the rows
/// swipe and folders change by a tap on a tab. Nothing pages while the
/// tabs are edited ([editing]).
///
/// ## Keys
///
/// Where a keyboard rules ([shortcuts]; desktop, and the web with a
/// mouse), Ctrl (Cmd on macOS) with 1 to 8 shows that page, with 9 the
/// last, and Ctrl (Cmd) with Shift and the up or down arrow the previous or
/// next one, while the pager's page is the top route.
class ChatListFilterPager extends StatefulWidget {
  /// The pages of [pages], each built by [pageBuilder], moved by
  /// [controller].
  const ChatListFilterPager({
    required this.pages,
    required this.controller,
    required this.pageBuilder,
    this.swipePolicy,
    this.editing,
    this.shortcuts,
    this.slide,
    super.key,
  });

  /// The pages and the one shown.
  final ChatListPages pages;

  /// The pager's controller, shared with the tabs that follow it.
  final SwipePagerController controller;

  /// Builds a page's list.
  final ChatListPageBuilder pageBuilder;

  /// How the rows swipe, for who takes a horizontal drag; null for the
  /// platform's preset ([ChatListSwipePolicy.forPlatform], the web by its
  /// width and input class).
  final ChatListSwipePolicy? swipePolicy;

  /// The tabs' edit mode: no page moves while it runs.
  final ChatListFilterTabsEditing? editing;

  /// Whether the folder keys work; null for the platform's (desktop, and
  /// the web with a mouse).
  final bool? shortcuts;

  /// The slide to a page shown another way than by a swipe; null for the
  /// platform's tabs' ([ChatListFilterTabsStyle.slide]).
  final MotionSpec? slide;

  @override
  State<ChatListFilterPager> createState() => _ChatListFilterPagerState();
}

class _ChatListFilterPagerState extends State<ChatListFilterPager> {
  bool _keys = false;

  ChatListPages get _pages => widget.pages;

  MotionSpec get _slide =>
      (widget.slide ??
              ChatListFilterTabsStyle.forPlatform(defaultTargetPlatform).slide)
          .withSpeed(ChromeMotionScope.of(context).speed);

  @override
  void initState() {
    super.initState();
    _follow(widget);
    if (widget.controller.page != _pages.index) {
      widget.controller.jumpTo(_pages.index);
    }
  }

  void _follow(ChatListFilterPager of) {
    of.pages
      ..addCurrentListener(_onCurrent)
      ..addScopesListener(_onScopes);
    of.editing?.addEditListener(_onEdit);
  }

  void _unfollow(ChatListFilterPager of) {
    of.pages
      ..removeCurrentListener(_onCurrent)
      ..removeScopesListener(_onScopes);
    of.editing?.removeEditListener(_onEdit);
  }

  @override
  void didUpdateWidget(ChatListFilterPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.pages, widget.pages) ||
        !identical(oldWidget.editing, widget.editing)) {
      _unfollow(oldWidget);
      _follow(widget);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keys =
        widget.shortcuts ??
        switch (defaultTargetPlatform) {
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux => true,
          _ => kIsWeb && !ChromeInputClass.of(context).isTouch,
        };
    if (keys != _keys) {
      _keys = keys;
      if (keys) {
        HardwareKeyboard.instance.addHandler(_onKey);
      } else {
        HardwareKeyboard.instance.removeHandler(_onKey);
      }
    }
  }

  @override
  void dispose() {
    if (_keys) HardwareKeyboard.instance.removeHandler(_onKey);
    _unfollow(widget);
    super.dispose();
  }

  // A page shown by a tap, a back or a key: the pager slides there.
  void _onCurrent(ChatListScope _) {
    // Who takes the drag is the shown page's rule.
    if (mounted) setState(() {});
    final controller = widget.controller;
    if (controller.page == _pages.index || controller.isDisposed) return;
    final slide = _slide;
    if (slide.duration == Duration.zero) {
      controller.jumpTo(_pages.index);
    } else {
      unawaited(
        controller.animateTo(
          _pages.index,
          duration: slide.duration,
          curve: slide.curve,
        ),
      );
    }
  }

  // The pages changed: the pager has them at the next frame, then rests on
  // the shown page's new place.
  void _onScopes(List<ChatListScope> _) {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = widget.controller;
      if (!mounted || controller.isDisposed) return;
      if (controller.page != _pages.index) controller.jumpTo(_pages.index);
    });
  }

  void _onEdit(ChatListFilterTabsEdit? _) {
    if (mounted) setState(() {});
  }

  // A swipe that settled on [page] shows it.
  void _onPage(int page) => _pages.selectAt(page);

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return false;
    final keyboard = HardwareKeyboard.instance;
    final command = defaultTargetPlatform == TargetPlatform.macOS
        ? keyboard.isMetaPressed
        : keyboard.isControlPressed;
    if (!command || keyboard.isAltPressed) return false;
    final key = event.logicalKey;
    if (keyboard.isShiftPressed) {
      final step = switch (key) {
        LogicalKeyboardKey.arrowDown => 1,
        LogicalKeyboardKey.arrowUp => -1,
        _ => 0,
      };
      if (step == 0) return false;
      _pages.selectAt(_pages.index + step);
      return true;
    }
    const digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
      LogicalKeyboardKey.digit8,
      LogicalKeyboardKey.digit9,
    ];
    final digit = digits.indexOf(key);
    if (digit < 0 || !_pages.paged) return false;
    _pages.selectAt(digit == 8 ? _pages.scopes.length - 1 : digit);
    return true;
  }

  ChatListSwipePolicy get _policy =>
      widget.swipePolicy ??
      ChatListSwipePolicy.forPlatform(
        defaultTargetPlatform,
        web: kIsWeb,
        compact: ChromeWidthClass.of(context).isCompact,
        touch: ChromeInputClass.of(context).isTouch,
      );

  @override
  Widget build(BuildContext context) {
    final policy = _policy;
    final paged = _pages.paged;
    final swipes =
        !(widget.editing?.editing ?? false) &&
        ChatSwipeActionOf.pagerSwipes(
          action: _pages.controller.swipeActionUnder(policy, filters: paged),
          place: _pages.index == 0
              ? ChatSwipePlace.main
              : ChatSwipePlace.filter,
          filters: paged,
        );
    final scopes = _pages.scopes;
    return SwipePager(
      controller: widget.controller,
      pageCount: scopes.length,
      keepAlive: const SwipePagerKeepAlive.recent(2),
      swipes: swipes,
      onPageChanged: _onPage,
      pageBuilder: (context, index) {
        final scope = scopes[index];
        return KeyedSubtree(
          key: ValueKey<ChatListScope>(scope),
          child: widget.pageBuilder(context, scope, _pages.controllerAt(index)),
        );
      },
    );
  }
}

/// What an empty folder's page shows: "No chats found" and a line under
/// it, centred. A host gives it as the folder's list's empty builder.
class ChatListFilterEmpty extends StatelessWidget {
  /// The empty folder's words.
  const ChatListFilterEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context).folders;
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              strings.emptyTitle,
              textAlign: TextAlign.center,
              style: base.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: palette.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              strings.emptyMessage,
              textAlign: TextAlign.center,
              style: base.copyWith(fontSize: 14, color: palette.onSurfaceMuted),
            ),
          ],
        ),
      ),
    );
  }
}
