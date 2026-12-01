import 'dart:async';

import 'package:chat_scroll_view_example/src/common/widgets/glass_header.dart';
import 'package:chat_ui/chat_ui.dart' show ConnectionStatusLine;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

/// The chat's header: back, the chat's avatar with its title and subtitle,
/// and the search and more-options buttons, on floating glass pills over
/// the top of the chat.
///
/// While the app is not online the subtitle gives way to the connection's
/// status ([ConnectionStatusLine]); the title stays. A chat with no
/// subtitle (saved messages) shows the status alone under the title, and
/// nothing while online.
///
/// The more-options button opens [menu] under it ([ChatHeaderMenu]). Back
/// and the menu share one [HeaderTapGuard]: a burst of taps opens one menu
/// or leaves once.
class ChatHeader extends StatefulWidget {
  /// The header of the chat [title].
  const ChatHeader({
    required this.title,
    required this.status,
    required this.avatarColor,
    this.subtitle,
    this.onBack,
    this.onSearch,
    this.menu = const [],
    super.key,
  });

  /// Key of the back button, for a test to tap.
  static const ValueKey<String> backKey = ValueKey<String>('chat-header-back');

  /// Key of the search button.
  static const ValueKey<String> searchKey = ValueKey<String>(
    'chat-header-search',
  );

  /// Key of the more-options button.
  static const ValueKey<String> menuKey = ValueKey<String>('chat-header-menu');

  /// The chat's name.
  final String title;

  /// What the chat says under its name while online (members, presence);
  /// null for none.
  final String? subtitle;

  /// The connection status shown (after the platform's grace).
  final ValueListenable<ConnectionStatus> status;

  /// The fill of the avatar behind the title's first letter.
  final Color avatarColor;

  /// Leaves the chat; completes with whether it left. No back button when
  /// null (the chat is the app's first page).
  final Future<bool> Function()? onBack;

  /// Opens or closes the chat's search; no search button when null.
  final VoidCallback? onSearch;

  /// The rows of the more-options menu; no button when empty.
  final List<ChatHeaderMenuEntry> menu;

  @override
  State<ChatHeader> createState() => _ChatHeaderState();
}

class _ChatHeaderState extends State<ChatHeader> {
  final HeaderTapGuard _guard = HeaderTapGuard();
  final GlobalKey _menuButton = GlobalKey();

  void _back() {
    if (widget.onBack case final onBack?) _guard.run(onBack, leaves: true);
  }

  void _openMenu() => _guard.run<void>(() async {
    if (_menuButton.currentContext?.findRenderObject() case final RenderBox box?
        when box.hasSize) {
      final anchor = box.localToGlobal(Offset.zero) & box.size;
      final chosen = await ChatHeaderMenu.show(
        context,
        anchor: anchor,
        entries: widget.menu,
      );
      // Once the menu is popped (it shrinks away under what the row
      // opens): the row's page is the only one over the chat.
      chosen?.onSelected();
    }
  });

  @override
  Widget build(BuildContext context) => GlassHeaderBar(
    leading: switch (widget.onBack) {
      _? => GlassHeaderButton.back(key: ChatHeader.backKey, onPressed: _back),
      null => null,
    },
    title: _ChatTitle(
      title: widget.title,
      subtitle: widget.subtitle,
      status: widget.status,
      avatarColor: widget.avatarColor,
    ),
    actions: [
      if (widget.onSearch case final onSearch?)
        GlassHeaderButton(
          key: ChatHeader.searchKey,
          label: 'Search',
          icon: const Icon(Icons.search_rounded),
          onPressed: onSearch,
        ),
      if (widget.menu.isNotEmpty)
        KeyedSubtree(
          key: _menuButton,
          child: GlassHeaderButton(
            key: ChatHeader.menuKey,
            label: 'More options',
            icon: const GlassHeaderDots(),
            onPressed: _openMenu,
          ),
        ),
    ],
  );
}

/// The avatar, the title and the subtitle in the middle pill.
class _ChatTitle extends StatelessWidget {
  const _ChatTitle({
    required this.title,
    required this.subtitle,
    required this.status,
    required this.avatarColor,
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
  final ValueListenable<ConnectionStatus> status;
  final Color avatarColor;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final subtitleStyle = base.copyWith(
      fontSize: subtitleSize,
      color: palette.onSurfaceMuted,
      height: 1.2,
    );
    final initial = title.characters.firstOrNull ?? '';
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 2, end: endInset),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: avatarSize,
              height: avatarSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: avatarColor,
                shape: BoxShape.circle,
              ),
              child: Text(
                initial,
                style: base.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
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

/// One row of the chat header's more-options menu.
@immutable
final class ChatHeaderMenuEntry {
  /// A row named [label] with [icon], running [onSelected] once the menu
  /// is popped.
  const ChatHeaderMenuEntry({
    required this.id,
    required this.icon,
    required this.label,
    required this.onSelected,
  });

  /// The row's name for a test ([ChatHeaderMenu.entryKey]).
  final String id;

  /// The row's glyph.
  final IconData icon;

  /// The row's words.
  final String label;

  /// What the row does.
  final VoidCallback onSelected;
}

/// The chat header's more-options menu: a glass card of rows that grows out
/// of the button's corner, over a clear barrier that closes it.
abstract final class ChatHeaderMenu {
  /// Key of the row of the entry [id].
  static ValueKey<String> entryKey(String id) =>
      ValueKey<String>('chat-header-menu-$id');

  /// The row's height.
  static const double rowHeight = 48;

  /// The narrowest the card gets.
  static const double minWidth = 196;

  /// How long the card takes to grow in, before the motion speed.
  static const Duration openDuration = Duration(milliseconds: 220);

  /// How long it takes to shrink away.
  static const Duration closeDuration = Duration(milliseconds: 150);

  /// Shows [entries] from [anchor] (the button, in global coordinates);
  /// completes with the chosen entry as the menu is popped, or null when
  /// it was dismissed.
  static Future<ChatHeaderMenuEntry?> show(
    BuildContext context, {
    required Rect anchor,
    required List<ChatHeaderMenuEntry> entries,
  }) {
    final speed = ChromeMotionScope.maybeOf(context)?.speed;
    return Navigator.of(context).push(
      _ChatHeaderMenuRoute(
        anchor: anchor,
        entries: entries,
        open: speed?.scale(openDuration) ?? openDuration,
        close: speed?.scale(closeDuration) ?? closeDuration,
      ),
    );
  }
}

final class _ChatHeaderMenuRoute extends PopupRoute<ChatHeaderMenuEntry> {
  _ChatHeaderMenuRoute({
    required this.anchor,
    required this.entries,
    required Duration open,
    required Duration close,
  }) : _open = open,
       _close = close,
       super(requestFocus: false);

  final Rect anchor;
  final List<ChatHeaderMenuEntry> entries;
  final Duration _open;
  final Duration _close;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Close menu';

  @override
  Duration get transitionDuration => _open;

  @override
  Duration get reverseTransitionDuration => _close;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final size = MediaQuery.sizeOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // The card's top end corner on the button's: it grows out of it.
    final top = anchor.top;
    return ChromeTextRoot(
      child: Stack(
        children: [
          PositionedDirectional(
            top: top.clamp(0, size.height),
            end: rtl
                ? anchor.left - GlassHeaderMetrics.pillGap / 2
                : size.width - anchor.right - GlassHeaderMetrics.pillGap / 2,
            child: _ChatHeaderMenuCard(
              entries: entries,
              animation: animation,
              onSelected: (entry) => Navigator.of(context).pop(entry),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatHeaderMenuCard extends StatelessWidget {
  const _ChatHeaderMenuCard({
    required this.entries,
    required this.animation,
    required this.onSelected,
  });

  final List<ChatHeaderMenuEntry> entries;
  final Animation<double> animation;
  final ValueChanged<ChatHeaderMenuEntry> onSelected;

  @override
  Widget build(BuildContext context) {
    final curve = animation.drive(CurveTween(curve: Curves.easeOutQuint));
    return AnimatedBuilder(
      animation: curve,
      builder: (context, child) => Transform.scale(
        scale: 0.6 + 0.4 * curve.value,
        alignment: AlignmentDirectional.topEnd.resolve(
          Directionality.of(context),
        ),
        child: GlassSurface(
          material: GlassMaterial.menu,
          opacity: curve.value.clamp(0, 1),
          child: child!,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: ChatHeaderMenu.minWidth),
        child: IntrinsicWidth(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final entry in entries)
                  _ChatHeaderMenuRow(
                    key: ChatHeaderMenu.entryKey(entry.id),
                    entry: entry,
                    onTap: () => onSelected(entry),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatHeaderMenuRow extends StatelessWidget {
  const _ChatHeaderMenuRow({
    required this.entry,
    required this.onTap,
    super.key,
  });

  final ChatHeaderMenuEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return Semantics(
      button: true,
      label: entry.label,
      excludeSemantics: true,
      child: ChromeInk(
        color: palette.onSurface.withAlpha(0x0F),
        onTap: onTap,
        child: SizedBox(
          height: ChatHeaderMenu.rowHeight,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 18, end: 24),
            child: Row(
              children: [
                Icon(entry.icon, size: 24, color: palette.onSurface),
                const SizedBox(width: 19),
                Flexible(
                  child: Text(
                    entry.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: ChromeTypography.of(
                      context,
                    ).copyWith(fontSize: 16, color: palette.onSurface),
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
