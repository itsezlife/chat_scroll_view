import 'dart:async';

import 'package:chat_ui/src/media_viewer/chat_viewer_icons.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The chat viewer's menus in the classic popup, dark over the viewer, the
/// first row at the card's top edge: the overflow menu of the item's
/// actions (a gap after each group), and the video settings (the speed
/// slider over the five speed presets, or over the qualities when the video
/// has a choice of them, then the loop). It fills the viewer's menu seam
/// (`ViewerChrome.presentMenu`), which `ChatViewerChrome.of` sets.
///
/// Both drop down over their button from its end corner. A press dragged
/// down out of the button opens the menu and slides over its rows: lifted on
/// one, it chooses it. A preset or a quality closes the settings; the slider
/// keeps them open while it sets the speed.
abstract final class ChatViewerMenu {
  /// The popup's colours: a near-black card, near-white rows, a blue for the
  /// check marks and the slider, a darker band between groups.
  static final ChromePalette palette = const ChromePalette.dark().copyWith(
    surface: const Color(0xF9222222),
    surfaceDim: const Color(0xFF181818),
    separator: const Color(0x00000000),
    onSurface: const Color(0xFFFAFAFA),
    onSurfaceMuted: const Color(0x99FAFAFA),
    iconActive: const Color(0xFFFAFAFA),
    accent: const Color(0xFF6BB6F9),
    onAccent: const Color(0xFFFFFFFF),
  );

  /// The popup's look.
  static final ChromeMenuLook look = ChromeMenuLook.classic(palette: palette);

  /// The playback speeds the settings list under the slider, with their
  /// names.
  static const List<(double, String)> presets = [
    (0.2, 'Very slow'),
    (0.5, 'Slow'),
    (1, 'Normal'),
    (1.5, 'Fast'),
    (2, 'Very fast'),
  ];

  /// Presents [menu] at its button; the seam's [ViewerMenuPresenter].
  ///
  /// The overflow menu follows the item's actions while it is up: a row
  /// the host takes away (a save that protection now denies) leaves the
  /// open menu.
  static PresentedMenu present(BuildContext context, ViewerMenu menu) {
    final entries = switch (menu) {
      final ViewerMoreMenu more => moreEntries(more),
      final ViewerSettingsMenu settings => settingsEntries(settings),
    };
    final handle = ChromeMenu.show(
      context,
      anchor: menu.anchor,
      entries: entries,
      look: look,
      byHold: menu.held,
    );
    if (menu case final ViewerMoreMenu more) {
      void follow() => handle.replaceEntries(moreEntries(more));
      more.liveActions.addListener(follow);
      unawaited(
        handle.closed.then((_) => more.liveActions.removeListener(follow)),
      );
    }
    return _ChromePresentedMenu(handle);
  }

  /// The overflow menu's rows as they are now ([ViewerMoreMenu.liveActions]):
  /// each action with its icon, in order, a gap after one that ends a group
  /// ([ViewerAction.endsGroup]) when rows follow it.
  static List<ChromeMenuEntry> moreEntries(ViewerMoreMenu menu) {
    final actions = menu.liveActions.value;
    return [
      for (final (index, action) in actions.indexed) ...[
        ChromeMenuEntry.action(
          id: 'viewer-more-$index',
          label: action.label,
          icon: action.icon,
          onSelected: () => menu.onSelected(action),
        ),
        if (action.endsGroup && index < actions.length - 1)
          const ChromeMenuEntry.gap(),
      ],
    ];
  }

  /// The settings' rows: the speed slider, a gap, then the qualities with
  /// the one playing checked when there is a choice, else the speed presets
  /// with the speed playing checked; last the loop, a toggle drawn in the
  /// accent while the video loops (when the viewer offers it). Choosing it
  /// turns the loop over and closes the settings.
  static List<ChromeMenuEntry> settingsEntries(ViewerSettingsMenu menu) {
    final settings = menu.settings;
    final rule = settings.speedRule;
    final speed = settings.speed.value;
    final qualities = settings.qualities;
    return [
      ChromeMenuEntry.custom(
        height: ChromeMenuSpeedSlider.height,
        builder: (context, _) => ValueListenableBuilder<double>(
          valueListenable: settings.speed,
          builder: (context, speed, _) => ChromeMenuSpeedSlider(
            speed: speed,
            label: menu.strings.speed,
            onChanged: (speed, {required isFinal}) =>
                settings.onSpeed(rule.settle(speed)),
          ),
        ),
      ),
      const ChromeMenuEntry.gap(),
      if (qualities.length > 1) ...[
        ChromeMenuEntry.subheader(menu.strings.quality),
        for (final quality in qualities)
          ChromeMenuEntry.action(
            id: 'viewer-quality-${quality.label}',
            label: quality.label,
            checked: quality == settings.quality,
            onSelected: () => settings.onQuality?.call(quality),
          ),
      ] else
        for (final (preset, name) in presets)
          ChromeMenuEntry.action(
            id: 'viewer-speed-$preset',
            label: name,
            checked: _isSpeed(speed, preset),
            onSelected: () => settings.onSpeed(preset),
          ),
      if ((settings.looping, settings.onLooping) case (
        final looping?,
        final onLooping?,
      ))
        ChromeMenuEntry.action(
          id: 'viewer-loop',
          label: menu.strings.loop,
          icon: ChatViewerGlyph.loop.icon,
          accented: looping.value,
          onSelected: () => onLooping(!looping.value),
        ),
    ];
  }

  // The preset a speed is: within a tenth, or a hundredth for the slowest,
  // whose neighbours on the slider are closer than a tenth.
  static bool _isSpeed(double speed, double preset) =>
      (speed - preset).abs() < (preset < 0.3 ? 0.01 : 0.1);
}

// A chrome menu as the viewer's seam sees it.
final class _ChromePresentedMenu implements PresentedMenu {
  const _ChromePresentedMenu(this.handle);

  final ChromeMenuHandle handle;

  @override
  Future<void> get closed => handle.closed;

  @override
  void close() => handle.close();

  @override
  void track(Offset global) => handle.track(global);

  @override
  void release() => handle.release();

  @override
  void cancel() => handle.cancel();
}
