import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ReactionChipPolicy$Desktop, ReactionChipPolicy$Mobile;
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chat_ui/src/reactions/reactors_controller.dart';
import 'package:chat_ui/src/reactions/reactors_list.dart';
import 'package:chat_ui/src/reactions/reactors_people.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:swipe_pager/swipe_pager.dart';

/// Who reacted, as a page of the message menu
/// (`ChatMessageMenuItem.page`): the way back, tabs where
/// [MessageReactors.hasTabs], and the list of the tab shown.
///
/// It is [width] wide and as tall as its list, up to
/// [ReactorsList.visibleRows] rows; another tab's height is reached with the
/// tab. A press on a person is told once ([onOpenUser]); the host closes the
/// menu.
class ReactorsMenuPage extends StatefulWidget {
  /// The page over [lists], which the host keeps while its menu is up.
  const ReactorsMenuPage({
    required this.lists,
    required this.people,
    required this.onBack,
    required this.onOpenUser,
    super.key,
  });

  /// The page's width.
  static const double width = 280;

  /// The height of the way back.
  static const double backHeight = 44;

  /// The height of the tabs.
  static const double tabsHeight = 44;

  /// The band over the list.
  static const double gap = 8;

  /// The key of the tab of [reaction], or of everyone's.
  static Key tabKey(Reaction? reaction) => ValueKey(('reactors-tab', reaction));

  /// The message's lists.
  final ReactorsLists lists;

  /// Names and pictures.
  final ReactorPeople people;

  /// Returns to the menu's rows.
  final VoidCallback onBack;

  /// A person was pressed.
  final ValueChanged<Reactor> onOpenUser;

  @override
  State<ReactorsMenuPage> createState() => _ReactorsMenuPageState();
}

class _ReactorsMenuPageState extends State<ReactorsMenuPage> {
  late final List<Reaction?> _tabs = [
    null,
    if (widget.lists.of.hasTabs)
      for (final ReactionCount(:reaction) in ReactionChipOrder.of(
        widget.lists.of.reactions,
        kind: widget.lists.of.kind,
      ))
        reaction,
  ];
  final SwipePagerController _pager = SwipePagerController();

  ChromeMotionSpeed get _speed =>
      (ChromeMotionScope.maybeOf(context) ?? ChromeMotionData.standard).speed;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == _pager.page) return;
    final tab = ReactorsTiming.tab.withSpeed(_speed);
    _pager.animateTo(index, duration: tab.duration, curve: tab.curve).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final reactors = widget.lists.of;
    final tabbed = _tabs.length > 1;
    final height = ReactorsTiming.height.withSpeed(_speed);
    return AnimatedContainer(
      duration: height.duration,
      curve: height.curve,
      width: ReactorsMenuPage.width,
      height:
          ReactorsMenuPage.backHeight +
          (tabbed ? ReactorsMenuPage.tabsHeight : 0) +
          ReactorsMenuPage.gap +
          ReactorsList.heightOf(reactors.countOf(_tabs[_pager.page])),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Back(onTap: widget.onBack),
          if (tabbed)
            _Tabs(
              tabs: _tabs,
              reactors: reactors,
              people: widget.people,
              pager: _pager,
              onSelect: _select,
            ),
          SizedBox(
            height: ReactorsMenuPage.gap,
            child: ColoredBox(color: palette.onSurface.withValues(alpha: 0.06)),
          ),
          Expanded(
            child: SwipePager(
              controller: _pager,
              pageCount: _tabs.length,
              // Takes the height of the page shown.
              onPageChanged: (_) => setState(() {}),
              pageBuilder: (context, index) => ReactorsList(
                key: ValueKey(_tabs[index]),
                reactors: reactors,
                controller: widget.lists.listOf(_tabs[index]),
                people: widget.people,
                onOpenUser: widget.onOpenUser,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final label = ChromeStringsScope.reactionOf(context).back;
    const style = ChromeMenuStyle.standard;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: ChromeInk(
        color: palette.onSurface.withAlpha(0x0F),
        onTap: onTap,
        child: SizedBox(
          height: ReactorsMenuPage.backHeight,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: style.rowInset),
            child: Row(
              children: [
                SizedBox(
                  width: style.labelInset,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ChromeIcon(
                      ChromeIconId.back,
                      size: style.iconSize,
                      color: palette.onSurface,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ChromeTypography.of(context).copyWith(
                      fontSize: style.fontSize,
                      color: palette.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Everyone's tab and one for each reaction, the one shown in the chosen
/// colours, which follow the pager.
class _Tabs extends StatefulWidget {
  const _Tabs({
    required this.tabs,
    required this.reactors,
    required this.people,
    required this.pager,
    required this.onSelect,
  });

  final List<Reaction?> tabs;
  final MessageReactors reactors;
  final ReactorPeople people;
  final SwipePagerController pager;
  final ValueChanged<int> onSelect;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  static const double _margin = 6;
  static const double _height = 32;
  static const double _iconInset = 8;
  static const double _iconSize = 24;

  late double _position = widget.pager.position;
  late final List<GlobalKey> _keys = [for (final _ in widget.tabs) GlobalKey()];

  @override
  void initState() {
    super.initState();
    widget.pager
      ..addPositionListener(_onPosition)
      ..addPageListener(_onPage);
  }

  @override
  void dispose() {
    widget.pager
      ..removePositionListener(_onPosition)
      ..removePageListener(_onPage);
    super.dispose();
  }

  void _onPosition(double position) => setState(() => _position = position);

  // The tab shown goes to the middle.
  void _onPage(int page) {
    setState(() {});
    final tab = _keys[page].currentContext;
    if (tab == null) return;
    final motion = ReactorsTiming.tab.withSpeed(
      (ChromeMotionScope.maybeOf(context) ?? ChromeMotionData.standard).speed,
    );
    Scrollable.ensureVisible(
      tab,
      alignment: 0.5,
      duration: motion.duration,
      curve: motion.curve,
    ).ignore();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: ReactorsMenuPage.tabsHeight,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      primary: false,
      padding: const EdgeInsets.all(_margin),
      child: Row(
        children: [
          for (final (index, reaction) in widget.tabs.indexed) ...[
            if (index > 0) const SizedBox(width: _margin),
            KeyedSubtree(key: _keys[index], child: _tab(index, reaction)),
          ],
        ],
      ),
    ),
  );

  Widget _tab(int index, Reaction? reaction) {
    final tokens = ChromeThemeScope.reactionChipOf(context);
    final policy = ReactionChipsGeometry.policyOf(context);
    final colors = switch (policy) {
      ReactionChipPolicy$Mobile() => tokens.phone,
      ReactionChipPolicy$Desktop() => tokens.desktop,
    }.incoming;
    final count = policy.countText(widget.reactors.countOf(reaction));
    final corners = BorderRadius.circular(_height / 2);
    void select() => widget.onSelect(index);
    return Semantics(
      key: ReactorsMenuPage.tabKey(reaction),
      button: true,
      selected: widget.pager.page == index,
      label: switch (reaction) {
        null => '${ChromeStringsScope.reactionOf(context).everyone}, $count',
        Reaction$Emoji(:final emoji) => '$emoji, $count',
        Reaction$Custom() => count,
      },
      excludeSemantics: true,
      onTap: select,
      child: Builder(
        builder: (context) {
          final shown = (1 - (_position - index).abs()).clamp(0.0, 1.0);
          final ink = Color.lerp(colors.text, colors.chosenText, shown)!;
          return ChromeInk(
            color: ink.withValues(alpha: 0.16),
            borderRadius: corners,
            onTap: select,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color.lerp(
                  colors.chosenFill.withAlpha(0x10),
                  colors.chosenFill,
                  shown,
                ),
                borderRadius: corners,
              ),
              child: SizedBox(
                height: _height,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(width: _iconInset),
                    switch (reaction) {
                      final reaction? => ReactionPicture(
                        reaction: reaction,
                        set: widget.people.set,
                        extent: _iconSize,
                      ),
                      null => ChromeIcon(
                        ChromeIconId.reaction,
                        size: _iconSize,
                        color: ink,
                      ),
                    },
                    const SizedBox(width: _iconInset),
                    Text(
                      count,
                      style: ChromeTypography.of(context).copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: ink,
                      ),
                    ),
                    const SizedBox(width: _iconInset),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
