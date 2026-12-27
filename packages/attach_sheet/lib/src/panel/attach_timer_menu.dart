import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/policy/attach_timer_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The menu of how long an item stays after it is opened: what it asks, the
/// values, and keeping it, the one in use checked.
abstract final class AttachTimerMenu {
  /// The menu's look: over the control, with no dim, in the colours of the
  /// page at [context].
  static ChromeMenuLook lookOf(BuildContext context) => ChromeMenuLook.classic(
    placement: ClassicMenuLook.popUp,
    palette: ChromeThemeScope.paletteOf(context),
  );

  /// The rows for an item that has [current], of [timers] and keeping it (a
  /// null timer). [onChosen] hears a value other than [current].
  ///
  /// With [onCustom] the last row asks for a time of the user's own; it says
  /// the one in use when that is none of [timers].
  static List<AttachMenuEntry> entriesOf(
    BuildContext context, {
    required List<AttachTimer> timers,
    required AttachTimer? current,
    required ValueChanged<AttachTimer?> onChosen,
    Future<void> Function(BuildContext context)? onCustom,
  }) {
    final strings = ChromeStringsScope.attachOf(context).timer;
    return [
      for (final timer in [...timers, null])
        AttachMenuEntry(
          id: switch (timer) {
            null => 'timer-never',
            AttachTimer(:final after?) => 'timer-${after.inSeconds}',
            _ => 'timer-once',
          },
          label: labelOf(strings, timer),
          checked: timer == current,
          onSelected: (_) async {
            if (timer != current) onChosen(timer);
          },
        ),
      if (onCustom != null)
        switch (current) {
          AttachTimer(:final after?) when !timers.contains(current) =>
            AttachMenuEntry(
              id: 'timer-custom',
              label: strings.customSeconds(after.inSeconds),
              checked: true,
              onSelected: onCustom,
            ),
          _ => AttachMenuEntry(
            id: 'timer-custom',
            label: strings.custom,
            onSelected: onCustom,
          ),
        },
    ];
  }

  /// What a value is called.
  static String labelOf(AttachTimerStrings strings, AttachTimer? timer) =>
      switch (timer) {
        null => strings.never,
        AttachTimer(:final after?) => strings.seconds(after.inSeconds),
        _ => strings.once,
      };

  /// What is told once an item of [kind] was given [timer].
  static String toldOf(
    AttachTimerStrings strings,
    AttachKind kind,
    AttachTimer? timer,
  ) {
    final isVideo = kind == AttachKind.video;
    return switch (timer) {
      null => isVideo ? strings.videoKept : strings.photoKept,
      AttachTimer(:final after?) =>
        isVideo
            ? strings.videoSeconds(after.inSeconds)
            : strings.photoSeconds(after.inSeconds),
      _ => isVideo ? strings.videoOnce : strings.photoOnce,
    };
  }

  /// Gives [item] of [selection] a [timer], or none; nothing once it has
  /// left the selection.
  static void set(
    AttachSelection selection,
    AttachItem item,
    AttachTimer? timer,
  ) {
    if (!selection.contains(item.id)) return;
    selection.update(
      item.id,
      (held) => held.copyWith(timer: timer, clearTimer: timer == null),
    );
  }

  /// What the menu asks, over its rows.
  static ChromeMenuEntry aboutOf(
    AttachTimerStrings strings,
    AttachTimerStyle style,
  ) => ChromeMenuEntry.custom(
    height: style.aboutHeight,
    minWidth: style.menuWidth,
    builder: (context, _) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          strings.about,
          key: const ValueKey('attach-timer-about'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ChromeTypography.of(context).copyWith(
            fontSize: style.aboutFontSize,
            color: ChromeMenuScope.colorsOf(context)?.muted,
          ),
        ),
      ),
    ),
  );
}
