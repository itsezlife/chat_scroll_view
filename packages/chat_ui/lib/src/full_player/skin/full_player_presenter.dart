import 'dart:async';

import 'package:chat_ui/src/full_player/full_player_controller.dart';
import 'package:chat_ui/src/full_player/full_player_policy.dart';
import 'package:chat_ui/src/full_player/full_player_state.dart';
import 'package:chat_ui/src/full_player/skin/full_player_panel.dart';
import 'package:chat_ui/src/full_player/skin/full_player_sheet.dart';
import 'package:chat_ui/src/full_player/skin/full_player_slots.dart';
import 'package:chat_ui/src/full_player/skin/full_player_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// Opens the full player on the surface its policy has for the window: a
/// sheet, a panel under what it was opened from, or none. One is up at a time.
///
/// ```dart
/// bar.addOpenListener((destination) {
///   if (destination is PlayerBarDestination$Player) {
///     presenter.open(context, anchor: rectOfTheBarsText);
///   }
/// });
/// ```
final class FullPlayerPresenter {
  /// Opens [full] in [style].
  FullPlayerPresenter({
    required this.full,
    required this.style,
    this.slots = const FullPlayerSlots(),
  });

  /// What it shows.
  final FullPlayerController full;

  /// How it looks.
  final FullPlayerStyle style;

  /// The parts the host draws.
  final FullPlayerSlots slots;

  VoidCallback? _close;

  /// Whether it is up.
  bool get isOpen => _close != null;

  /// Opens it over [context]; whether it is up then. A panel stands under
  /// [anchor], a place on the screen, or under what [context] is of.
  ///
  /// The keyboard goes down as a sheet opens, and stays down as it closes.
  bool open(BuildContext context, {Rect? anchor}) {
    if (isOpen) return true;
    if (full.value is! FullPlayerState$Open) return false;
    final form = full.policy.form.of(
      ChromeWidthClass.fromSize(MediaQuery.sizeOf(context)),
      ChromeInputClass.of(context),
    );
    switch (form) {
      case FullPlayerForm.none:
        return false;
      case FullPlayerForm.sheet:
        _openSheet(context);
      case FullPlayerForm.panel:
        if (!FullPlayerPanel.isWorthwhile(full, style)) return false;
        _openPanel(context, anchor);
    }
    return true;
  }

  /// Closes it.
  void close() => _close?.call();

  void _openSheet(BuildContext context) {
    final key = GlobalKey();
    final gone = ChromeSheetRoute.show<void>(
      context,
      opening: style.sheet.opening,
      barrierColor: ChromeThemeScope.fullPlayerOf(context).scrim,
      builder: (_) =>
          FullPlayerSheet(key: key, full: full, style: style, slots: slots),
    );
    _close = () {
      final page = key.currentContext;
      final route = page == null ? null : ModalRoute.of(page);
      if (page == null || route == null || !route.isActive) return;
      final navigator = Navigator.of(page);
      route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
    };
    unawaited(
      gone.whenComplete(() {
        _close = null;
        // The next one opens on the whole list.
        if (!full.isDisposed) full.search('');
      }),
    );
  }

  void _openPanel(BuildContext context, Rect? anchor) {
    final overlay = Overlay.of(context);
    final page = overlay.context.findRenderObject()! as RenderBox;
    final box = context.findRenderObject()! as RenderBox;
    final at = anchor ?? (box.localToGlobal(Offset.zero) & box.size);
    final place = page.globalToLocal(at.topLeft) & at.size;
    final leaves = ValueNotifier(false);
    late final OverlayEntry entry;
    var isGone = false;
    entry = OverlayEntry(
      builder: (_) => ValueListenableBuilder(
        valueListenable: leaves,
        builder: (_, isLeaving, _) => FullPlayerPanelLayer(
          panel: FullPlayerPanel(full: full, style: style, slots: slots),
          anchor: place,
          isLeaving: isLeaving,
          onLeave: close,
          onGone: () {
            if (isGone) return;
            isGone = true;
            entry
              ..remove()
              ..dispose();
            leaves.dispose();
          },
        ),
      ),
    );
    _close = () {
      _close = null;
      if (!isGone) leaves.value = true;
    };
    overlay.insert(entry);
  }
}
