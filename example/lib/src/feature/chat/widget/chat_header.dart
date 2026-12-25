import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/widget/glass_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/cap_hit_shake.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header_motion.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/selection_cap_haptic.dart';
import 'package:chat_ui/chat_ui.dart' show ChatAvatar, ConnectionStatusLine;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// One button of the header's end pill.
@immutable
final class ChatHeaderAction {
  /// A button named [label] showing [icon] that runs [onPressed].
  const ChatHeaderAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  /// Which action it is: a key for its button ([ChatHeader.actionKey]) and
  /// what an action that comes or goes is followed by.
  final String id;

  /// What the button is called to assistive technology.
  final String label;

  /// The glyph.
  final Widget icon;

  /// What the button does.
  final VoidCallback onPressed;
}

/// What the header shows: the chat, the search or the message selection.
enum ChatHeaderMode {
  /// The chat's back, avatar and title, search and more options.
  chat,

  /// The search field across the bar, after the back.
  search,

  /// An X, the count of selected messages and the actions on them.
  selection,
}

/// The chat's header: three floating glass pills over the top of the chat,
/// back, the middle one and the end one, in each of its modes
/// ([ChatHeaderMode]).
///
/// - **Chat**: the back, the chat's avatar with its title and subtitle (the
///   subtitle gives way to the connection's status while the app is not
///   online, [ConnectionStatusLine]) in a pill that takes all the room
///   between the back and the end pill, and search and more options at the
///   end. The more-options button opens
///   [menu] growing out of the end pill ([ChromeMenuAnchor]), on a tap or a
///   held press that then slides over the rows.
/// - **Search** ([searchOpen]): the title fades to 0.95 of its size as the
///   middle pill stretches over the end pill's room as it narrows away;
///   [searchField] fades in over the middle pill.
/// - **Selection** ([selectionCount] above 0): the back arrow turns into an
///   X, the title fades out as the count fades in over the middle pill, and the end pill takes [selectionActions], rising into place,
///   its width following them. An action that comes or goes with the
///   selection fades, and the others move over it. Leaving, the count and
///   the actions stay as they were while they fade.
///
/// The back button calls [onBack] in every mode: the host decides what a
/// back from the header does (ends the selection, ends the search, leaves).
/// A burst of taps on it acts once, and a back that left the page keeps it
/// shut ([HeaderTapGuard]).
class ChatHeader extends StatefulWidget {
  /// The header of the chat [title].
  const ChatHeader({
    required this.title,
    required this.status,
    required this.chat,
    this.avatarVersion,
    this.subtitle,
    this.subtitleBuilder,
    this.onBack,
    this.backInChat = true,
    this.onSearch,
    this.searchOpen = false,
    this.searchField,
    this.menu = const [],
    this.onMenuOpenChanged,
    this.selectionCount = 0,
    this.selectionActions = const [],
    this.selectionCapHits,
    this.onTitleTap,
    this.underStatusBar = true,
    super.key,
  }) : preview = false;

  /// The header of a chat shown as a preview: no back, the avatar and the
  /// title from the start edge, no search and no more options, not under
  /// the status bar (the card sits below it); a press on the avatar and
  /// the title opens the chat fully as it lifts (`PeekExpandsOnLift`).
  const ChatHeader.preview({
    required this.title,
    required this.status,
    required this.chat,
    this.avatarVersion,
    this.subtitle,
    this.subtitleBuilder,
    super.key,
  }) : preview = true,
       onTitleTap = null,
       onBack = null,
       backInChat = false,
       onSearch = null,
       searchOpen = false,
       searchField = null,
       menu = const [],
       onMenuOpenChanged = null,
       selectionCount = 0,
       selectionActions = const [],
       selectionCapHits = null,
       underStatusBar = false;

  /// Key of the avatar and the title, for a test to tap.
  static const ValueKey<String> titleKey = ValueKey<String>(
    'chat-header-title',
  );

  /// Key of the back button, for a test to tap.
  static const ValueKey<String> backKey = ValueKey<String>('chat-header-back');

  /// The back's glyph: the arrow that turns into the selection's X over
  /// [ChatHeaderMotion.backMorph].
  static const ChromeBackGlyph backGlyph = ChromeBackGlyph(
    motion: ChatHeaderMotion.backMorph,
  );

  /// Key of the search button.
  static const ValueKey<String> searchKey = ValueKey<String>(
    'chat-header-search',
  );

  /// Key of the more-options button.
  static const ValueKey<String> menuKey = ValueKey<String>('chat-header-menu');

  /// What the more-options menu's rows measure: the glass menu's, 5 above
  /// the first row and below the last.
  static const ChromeMenuStyle menuStyle = ChromeMenuStyle.glass;

  /// Key of the selection's count.
  static const ValueKey<String> countKey = ValueKey<String>(
    'chat-header-count',
  );

  /// Key of the button of the selection's action [id].
  static ValueKey<String> actionKey(String id) =>
      ValueKey<String>('chat-header-action-$id');

  /// The chat's name.
  final String title;

  /// What the chat says under its name while online (members, presence);
  /// null for none.
  final String? subtitle;

  /// The whole subtitle line in the header's [TextStyle], the connection
  /// status included (a presence line); over [subtitle] when given.
  final Widget Function(TextStyle style)? subtitleBuilder;

  /// The connection status shown (after the platform's grace).
  final ValueListenable<ConnectionStatus> status;

  /// The chat's id: its avatar is the one its list row shows
  /// (`ChatAvatar`): its initials on the gradient its id picks, the host's
  /// picture over them, the bookmark when the host says it is the saved
  /// chat (`ChatIdentityScope`).
  final String chat;

  /// Changes whenever the chat's picture changes; null when it has none.
  final int? avatarVersion;

  /// The header's back, in every mode; completes with whether it left the
  /// page. No back button when null.
  final Future<bool> Function()? onBack;

  /// Whether the back button shows in the chat mode (a pushed chat); the
  /// search and the selection always show theirs.
  final bool backInChat;

  /// Opens the search; no search button when null.
  final VoidCallback? onSearch;

  /// Whether the search is open.
  final bool searchOpen;

  /// The search field, shown while [searchOpen].
  final Widget? searchField;

  /// The rows of the more-options menu; no button when empty.
  final List<ChromeMenuEntry> menu;

  /// Called as the more-options menu opens (true) and once it has gone.
  final ValueChanged<bool>? onMenuOpenChanged;

  /// How many messages are selected; 0 outside the selection.
  final int selectionCount;

  /// The actions on the selected messages, in order.
  final List<ChatHeaderAction> selectionActions;

  /// Each tick is a selection that could not grow: the count shakes.
  final ValueListenable<int>? selectionCapHits;

  /// A tap on the avatar and the title in the chat mode; none when null.
  final VoidCallback? onTitleTap;

  /// Whether the bar sits under the status bar (its top inset added).
  final bool underStatusBar;

  /// Whether it is a preview's header ([ChatHeader.preview]).
  final bool preview;

  /// The mode of a header with these values: the selection over the search
  /// over the chat.
  ChatHeaderMode get mode => switch ((selectionCount > 0, searchOpen)) {
    (true, _) => ChatHeaderMode.selection,
    (false, true) => ChatHeaderMode.search,
    (false, false) => ChatHeaderMode.chat,
  };

  @override
  State<ChatHeader> createState() => _ChatHeaderState();
}

class _ChatHeaderState extends State<ChatHeader> with TickerProviderStateMixin {
  final HeaderTapGuard _guard = HeaderTapGuard();
  late final AnimationController _$search = _controller(widget.searchOpen);
  late final AnimationController _$field = _controller(widget.searchOpen);
  late final AnimationController _$selection = _controller(_selecting);
  late final AnimationController _$rise = _controller(true);
  late final AnimationController _$end = _controller(true);
  late double _endFrom = _endTarget;
  late double _endTo = _endFrom;

  // The count and the actions shown: frozen while the selection fades out.
  late int _count = widget.selectionCount;
  late List<ChatHeaderAction> _actions = widget.selectionActions;
  // A new row of actions for each selection, so the first ones rise in
  // together rather than one by one.
  int _selectionRun = 0;

  bool get _selecting => widget.selectionCount > 0;

  AnimationController _controller(bool on) =>
      AnimationController(vsync: this, value: on ? 1 : 0);

  int get _chatActionCount =>
      (widget.onSearch == null ? 0 : 1) + (widget.menu.isEmpty ? 0 : 1);

  static double _pillWidthOf(int buttons) => switch (buttons) {
    0 => 0,
    1 => GlassHeaderMetrics.pillHeight,
    _ =>
      GlassHeaderMetrics.actionExtent * buttons +
          (GlassHeaderMetrics.pillHeight - GlassHeaderMetrics.actionExtent),
  };

  double get _endTarget => switch (widget.mode) {
    ChatHeaderMode.chat => _pillWidthOf(_chatActionCount),
    ChatHeaderMode.search => 0,
    ChatHeaderMode.selection => _pillWidthOf(widget.selectionActions.length),
  };

  double get _endWidth => lerpDouble(
    _endFrom,
    _endTo,
    ChatHeaderMotion.endPillWidth.curve.transform(_$end.value),
  )!;

  Duration _scaled(MotionSpec spec) =>
      ChromeMotionScope.of(context).speed.scale(spec.duration);

  void _play(AnimationController controller, MotionSpec spec, bool on) {
    controller.duration = _scaled(spec);
    if (on) {
      unawaited(controller.forward());
    } else {
      unawaited(controller.reverse());
    }
  }

  @override
  void didUpdateWidget(ChatHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasSelecting = oldWidget.selectionCount > 0;
    if (_selecting) {
      _count = widget.selectionCount;
      _actions = widget.selectionActions;
    }
    if (wasSelecting != _selecting) {
      _play(_$selection, ChatHeaderMotion.selection, _selecting);
      if (_selecting) {
        _selectionRun++;
        _$rise.duration = _scaled(ChatHeaderMotion.actionsRise);
        unawaited(_$rise.forward(from: 0));
      }
    }
    if (oldWidget.searchOpen != widget.searchOpen) {
      _play(_$search, ChatHeaderMotion.search, widget.searchOpen);
      _play(_$field, ChatHeaderMotion.searchField, widget.searchOpen);
    }
    final target = _endTarget;
    if (target != _endTo) {
      _endFrom = _endWidth;
      _endTo = target;
      _$end.duration = _scaled(ChatHeaderMotion.endPillWidth);
      unawaited(_$end.forward(from: 0));
    }
  }

  @override
  void dispose() {
    for (final controller in [_$search, _$field, _$selection, _$rise, _$end]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _back() {
    if (widget.onBack case final onBack?) {
      _guard.run(onBack, leaves: widget.mode == ChatHeaderMode.chat);
    }
  }

  double get _searchFactor =>
      ChatHeaderMotion.search.curve.transform(_$search.value);

  double get _fieldFactor =>
      ChatHeaderMotion.searchField.curve.transform(_$field.value);

  double get _selectionFactor =>
      ChatHeaderMotion.selection.curve.transform(_$selection.value);

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      top: widget.underStatusBar ? MediaQuery.viewPaddingOf(context).top : 0,
    ),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: GlassHeaderMetrics.maxTextScale,
      child: SizedBox(
        height: GlassHeaderMetrics.barHeight,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _$search,
            _$field,
            _$selection,
            _$rise,
            _$end,
          ]),
          builder: (context, _) => _bar(context),
        ),
      ),
    ),
  );

  Widget _bar(BuildContext context) {
    final mode = widget.mode;
    final s = _searchFactor;
    final a = _selectionFactor;
    final field = _fieldFactor;
    final hasBack = widget.onBack != null;
    final backPresence = !hasBack
        ? 0.0
        : widget.backInChat
        ? 1.0
        : (s > a ? s : a);
    final titleShown = (1 - s) * (1 - a);
    return CustomMultiChildLayout(
      delegate: _ChatHeaderLayout(
        backPresence: backPresence,
        endWidth: _endWidth,
        textDirection: Directionality.of(context),
      ),
      children: [
        LayoutId(
          id: _Slot.back,
          child: hasBack && backPresence > 0
              ? GlassSurface(
                  material: GlassMaterial.header,
                  cornerRadius: GlassHeaderMetrics.pillHeight / 2,
                  opacity: backPresence,
                  child: IgnorePointer(
                    ignoring: backPresence < 0.5,
                    child: GlassHeaderButton(
                      key: ChatHeader.backKey,
                      label: switch (mode) {
                        ChatHeaderMode.selection =>
                          context.l10n.actionClearSelection,
                        ChatHeaderMode.search => context.l10n.actionCloseSearch,
                        ChatHeaderMode.chat => context.l10n.actionBack,
                      },
                      lone: true,
                      icon: AnimatedChromeGlyph(
                        glyph: ChatHeader.backGlyph,
                        state: _selecting
                            ? ChromeBackGlyphState.close
                            : ChromeBackGlyphState.back,
                      ),
                      onPressed: _back,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        LayoutId(
          id: _Slot.middle,
          child: const GlassSurface(
            material: GlassMaterial.header,
            cornerRadius: GlassHeaderMetrics.pillHeight / 2,
            child: SizedBox.expand(),
          ),
        ),
        LayoutId(
          id: _Slot.title,
          child: IgnorePointer(
            ignoring: mode != ChatHeaderMode.chat,
            child: Opacity(
              opacity: titleShown,
              child: Transform.scale(
                scale: lerpDouble(
                  ChatHeaderMotion.titleFadeScale,
                  1,
                  titleShown,
                ),
                alignment: AlignmentDirectional.centerStart,
                // In a preview a press on the title opens the chat fully
                // as it lifts, held or moved, and is not the title's.
                child: PeekExpandsOnLift(
                  enabled: widget.preview,
                  child: GestureDetector(
                    key: ChatHeader.titleKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onTitleTap,
                    child: _ChatTitle(
                      title: widget.title,
                      subtitle: widget.subtitle,
                      subtitleBuilder: widget.subtitleBuilder,
                      status: widget.status,
                      chat: widget.chat,
                      avatarVersion: widget.avatarVersion,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        LayoutId(
          id: _Slot.count,
          child: a == 0 ? const SizedBox.shrink() : _countOf(context, a),
        ),
        LayoutId(
          id: _Slot.field,
          child: switch (widget.searchField) {
            final searchField? when field > 0 || widget.searchOpen =>
              IgnorePointer(
                ignoring: mode != ChatHeaderMode.search,
                child: Opacity(opacity: field, child: searchField),
              ),
            _ => const SizedBox.shrink(),
          },
        ),
        LayoutId(id: _Slot.end, child: _endPill(context, mode, a, field)),
      ],
    );
  }

  Widget _countOf(BuildContext context, double shown) {
    final palette = ChromeThemeScope.paletteOf(context);
    final text = context.l10n.chatMessagesSelected(_count);
    final count = ChromeRollingText(
      key: ChatHeader.countKey,
      text: text,
      motion: ChatHeaderMotion.countRoll,
      split: ChromeRollingSplit.words,
      // Laid out at a fixed width and faded where the room ends, so a long
      // count fades out rather than showing an ellipsis at the edge.
      layoutWidth: ChatHeaderMotion.countLayoutWidth,
      fadeOverflow: true,
      style: ChromeTypography.of(context).copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: palette.onSurface,
      ),
    );
    return Opacity(
      opacity: shown,
      child: switch (widget.selectionCapHits) {
        final hits? => CapHitShake(
          hits: hits,
          onHit: playSelectionCapHaptic,
          child: count,
        ),
        null => count,
      },
    );
  }

  Widget _chatActions({required bool interactive}) {
    final count = _chatActionCount;
    final lone = count == 1;
    final buttons = [
      if (widget.onSearch case final onSearch?)
        GlassHeaderButton(
          key: interactive ? ChatHeader.searchKey : null,
          label: context.l10n.actionSearch,
          lone: lone,
          icon: const ChromeIcon(ChromeIconId.search),
          onPressed: onSearch,
        ),
      if (widget.menu.isNotEmpty)
        ChromeMenuTrigger(
          child: Builder(
            builder: (context) => GlassHeaderButton(
              key: interactive ? ChatHeader.menuKey : null,
              label: context.l10n.actionMoreOptions,
              lone: lone,
              icon: const ChromeIcon(ChromeIconId.more),
              onPressed: () => unawaited(ChromeMenuAnchor.of(context).open()),
            ),
          ),
        ),
    ];
    return _EndRow(children: buttons);
  }

  Widget _endPill(
    BuildContext context,
    ChatHeaderMode mode,
    double selection,
    double field,
  ) {
    final width = _endWidth;
    final presence = (width / GlassHeaderMetrics.pillHeight).clamp(0.0, 1.0);
    final rise = lerpDouble(
      ChatHeaderMotion.actionsRiseFrom,
      1,
      ChatHeaderMotion.actionsRise.curve.transform(_$rise.value),
    )!;
    final chatShown = (1 - selection) * (1 - field);
    final pill = GlassSurface(
      material: GlassMaterial.header,
      cornerRadius: GlassHeaderMetrics.pillHeight / 2,
      opacity: presence,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (chatShown > 0)
              IgnorePointer(
                ignoring: mode != ChatHeaderMode.chat,
                child: Opacity(
                  opacity: chatShown,
                  child: _chatActions(interactive: true),
                ),
              ),
            if (selection > 0)
              IgnorePointer(
                ignoring: mode != ChatHeaderMode.selection,
                child: Opacity(
                  opacity: selection,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(1, rise, 1),
                    child: _SelectionActions(
                      key: ValueKey<int>(_selectionRun),
                      actions: _actions,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (widget.menu.isEmpty) return pill;
    return ChromeMenuAnchor(
      entries: () => widget.menu,
      onOpenChanged: widget.onMenuOpenChanged,
      dismissLabel: context.l10n.actionCloseMenu,
      look: GlassMenuLook(
        // The menu grows out of the end pill in the header's colours,
        // keeping the menu's own shape and frost.
        anchorMaterial: GlassMaterial.header,
        material: GlassMaterial.menu.copyWith(colorRole: GlassColorRole.header),
        style: ChatHeader.menuStyle,
        content: SizedBox(
          width: width,
          height: GlassHeaderMetrics.pillHeight,
          child: _chatActions(interactive: false),
        ),
      ),
      child: pill,
    );
  }
}

enum _Slot { back, middle, title, count, field, end }

/// The bar's pills: the back at the start edge, the end pill at the other,
/// [endWidth] wide (round below a pill's height, fading), and the middle
/// one between, over all the room left. The count and the search field sit over the middle pill.
class _ChatHeaderLayout extends MultiChildLayoutDelegate {
  _ChatHeaderLayout({
    required this.backPresence,
    required this.endWidth,
    required this.textDirection,
  });

  final TextDirection textDirection;
  final double backPresence;
  final double endWidth;

  /// The count's start inside the middle pill.
  static const double countInset = 17;

  /// The search field's start inside the middle pill.
  static const double fieldInset = 16;

  @override
  void performLayout(Size size) {
    const edge = GlassHeaderMetrics.edgeInset;
    const gap = GlassHeaderMetrics.pillGap;
    const pill = GlassHeaderMetrics.pillHeight;
    final top = (size.height - pill) / 2;
    final rtl = textDirection == TextDirection.rtl;
    double x(double start, double width) =>
        rtl ? size.width - start - width : start;

    layoutChild(_Slot.back, BoxConstraints.tight(const Size(pill, pill)));
    positionChild(_Slot.back, Offset(x(edge, pill), top));

    final endPresence = (endWidth / pill).clamp(0.0, 1.0);
    final endPainted = endWidth < pill ? pill : endWidth;
    final start = edge + (pill + gap) * backPresence;
    final end = size.width - edge - endWidth - gap * endPresence;
    final room = (end - start).clamp(0.0, double.infinity);

    final title = layoutChild(
      _Slot.title,
      BoxConstraints(minWidth: room, maxWidth: room, maxHeight: pill),
    );
    positionChild(
      _Slot.title,
      Offset(x(start, title.width), top + (pill - title.height) / 2),
    );

    layoutChild(_Slot.middle, BoxConstraints.tight(Size(room, pill)));
    positionChild(_Slot.middle, Offset(x(start, room), top));

    final count = layoutChild(
      _Slot.count,
      BoxConstraints(
        maxWidth: (room - countInset - 8).clamp(0.0, double.infinity),
        maxHeight: pill,
      ),
    );
    positionChild(
      _Slot.count,
      Offset(
        x(start + countInset, count.width),
        top + (pill - count.height) / 2,
      ),
    );

    final fieldWidth = (room - fieldInset).clamp(0.0, double.infinity);
    layoutChild(_Slot.field, BoxConstraints.tight(Size(fieldWidth, pill)));
    positionChild(_Slot.field, Offset(x(start + fieldInset, fieldWidth), top));

    layoutChild(_Slot.end, BoxConstraints.tight(Size(endPainted, pill)));
    positionChild(
      _Slot.end,
      Offset(x(size.width - edge - endPainted, endPainted), top),
    );
  }

  @override
  bool shouldRelayout(_ChatHeaderLayout oldDelegate) =>
      oldDelegate.textDirection != textDirection ||
      oldDelegate.backPresence != backPresence ||
      oldDelegate.endWidth != endWidth;
}

/// The end pill's buttons, against its end edge: one is centred in the
/// round pill, several sit [GlassHeaderMetrics.actionExtent] apart, inset by
/// what makes the end ones as round as the lone one.
class _EndRow extends StatelessWidget {
  const _EndRow({required this.children});

  final List<Widget> children;

  @override
  // Unconstrained across: while the pill narrows (into the search, or for
  // an action that goes) the row keeps its width and the pill clips it.
  Widget build(BuildContext context) => OverflowBox(
    alignment: AlignmentDirectional.centerEnd,
    minWidth: 0,
    maxWidth: double.infinity,
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: children.length <= 1
            ? 0
            : (GlassHeaderMetrics.pillHeight -
                      GlassHeaderMetrics.actionExtent) /
                  2,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );
}

/// The selection's actions, against the end pill's end edge. Those given
/// first show at once; an action that comes later moves the others aside,
/// then fades in, and one that goes fades out, then the others close up
/// over it ([ChatHeaderActionChange]).
class _SelectionActions extends StatefulWidget {
  const _SelectionActions({required this.actions, super.key});

  final List<ChatHeaderAction> actions;

  @override
  State<_SelectionActions> createState() => _SelectionActionsState();
}

final class _Slotted {
  _Slotted(this.action, this.change, {required this.coming});

  ChatHeaderAction action;
  final AnimationController change;
  bool coming;
}

class _SelectionActionsState extends State<_SelectionActions>
    with TickerProviderStateMixin {
  late final List<_Slotted> _$slots = [
    for (final action in widget.actions)
      _Slotted(
        action,
        AnimationController(vsync: this, value: 1),
        coming: true,
      ),
  ];

  @override
  void didUpdateWidget(_SelectionActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = {for (final action in widget.actions) action.id};
    final span = ChromeMotionScope.of(
      context,
    ).speed.scale(ChatHeaderActionChange.span);
    // Going: in place, until their change ends.
    for (final slot in _$slots) {
      if (!ids.contains(slot.action.id) && slot.coming) {
        slot.coming = false;
        _run(slot, span);
      }
    }
    // Staying (with their latest callbacks) and coming, in the new order,
    // each after the slot of the action before it.
    var at = 0;
    for (final action in widget.actions) {
      final index = _$slots.indexWhere((slot) => slot.action.id == action.id);
      if (index >= 0) {
        final slot = _$slots[index]..action = action;
        if (!slot.coming) {
          slot.coming = true;
          _run(slot, span);
        }
        at = index + 1;
      } else {
        final slot = _Slotted(
          action,
          AnimationController(vsync: this),
          coming: true,
        );
        _$slots.insert(at, slot);
        at++;
        _run(slot, span);
      }
    }
  }

  void _run(_Slotted slot, Duration span) {
    slot.change
      ..duration = span
      ..stop();
    unawaited(
      slot.change.forward(from: 0).whenComplete(() {
        if (!mounted || slot.coming) return;
        setState(() {
          _$slots.remove(slot);
          slot.change.dispose();
        });
      }),
    );
  }

  @override
  void dispose() {
    for (final slot in _$slots) {
      slot.change.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([for (final slot in _$slots) slot.change]),
    builder: (context, _) => _EndRow(
      children: [
        for (final slot in _$slots)
          _slot(
            slot,
            slot.coming
                ? ChatHeaderActionChange.coming(slot.change.value)
                : ChatHeaderActionChange.going(slot.change.value),
          ),
      ],
    ),
  );

  Widget _slot(_Slotted slot, ChatHeaderActionChange change) => SizedBox(
    width: GlassHeaderMetrics.actionExtent * change.room,
    child: OverflowBox(
      minWidth: GlassHeaderMetrics.actionExtent,
      maxWidth: GlassHeaderMetrics.actionExtent,
      child: IgnorePointer(
        ignoring: !slot.coming,
        child: Opacity(
          opacity: change.opacity,
          child: GlassHeaderButton(
            key: ChatHeader.actionKey(slot.action.id),
            label: slot.action.label,
            icon: slot.action.icon,
            onPressed: slot.action.onPressed,
          ),
        ),
      ),
    ),
  );
}

/// The avatar, the title and the subtitle in the middle pill.
class _ChatTitle extends StatelessWidget {
  const _ChatTitle({
    required this.title,
    required this.subtitle,
    required this.subtitleBuilder,
    required this.status,
    required this.chat,
    required this.avatarVersion,
  });

  /// The avatar's diameter, 2 in from the pill's edge.
  static const double avatarSize = 42;

  /// From the avatar's end to the title.
  static const double titleGap = 8;

  /// After the title, to the pill's end.
  static const double endInset = 16;

  static const double titleSize = 17.5;
  static const double subtitleSize = 13.5;

  final String title;
  final String? subtitle;
  final Widget Function(TextStyle style)? subtitleBuilder;
  final ValueListenable<ConnectionStatus> status;
  final String chat;
  final int? avatarVersion;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final subtitleStyle = base.copyWith(
      fontSize: subtitleSize,
      color: palette.onSurfaceMuted,
      height: 1.2,
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 2, end: endInset),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: ChatAvatar(
              chat: chat,
              title: title,
              size: avatarSize,
              savedIconSize: ChatAvatar.headerSavedIconSize,
              avatarVersion: avatarVersion,
            ),
          ),
          const SizedBox(width: titleGap),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: base.copyWith(
                    fontSize: titleSize,
                    fontWeight: FontWeight.w600,
                    color: palette.onSurface,
                    height: 1.2,
                  ),
                ),
                if (subtitleBuilder case final build?)
                  build(subtitleStyle)
                else
                  ConnectionStatusLine(
                    status: status,
                    style: subtitleStyle,
                    child: switch (subtitle) {
                      final text? => Text(
                        text,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: subtitleStyle,
                      ),
                      null => const SizedBox.shrink(),
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
