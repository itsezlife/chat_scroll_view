import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart'
    show Slider, SliderTheme, SliderThemeData, Switch;
import 'package:flutter/widgets.dart';

/// The geometry and type of the settings list.
abstract final class SettingsMetrics {
  /// A one-line row's height.
  static const double rowHeight = 50;

  /// From the screen's side to a row's text.
  static const double sideInset = 20;

  /// From the screen's side to a row's text after an icon.
  static const double iconTextInset = 68;

  /// A row's text size.
  static const double textSize = 16;

  /// A row's second line, and the hint under a section.
  static const double detailSize = 13;

  /// A section header's text size.
  static const double headerSize = 14;

  /// The gap between two sections.
  static const double sectionGap = 12;
}

/// One section of the settings: an accent [title] over its [rows] on the
/// surface, and an optional [footer] hint under it on the page.
class SettingsSection extends StatelessWidget {
  /// A section titled [title].
  const SettingsSection({
    required this.title,
    required this.rows,
    this.footer,
    super.key,
  });

  /// The section's name.
  final String title;

  /// The rows, top to bottom.
  final List<Widget> rows;

  /// A hint under the section, on the page's background.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: palette.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  SettingsMetrics.sideInset,
                  15,
                  SettingsMetrics.sideInset,
                  8,
                ),
                child: Text(
                  title,
                  style: base.copyWith(
                    fontSize: SettingsMetrics.headerSize,
                    fontWeight: FontWeight.w600,
                    color: palette.accent,
                  ),
                ),
              ),
              ...rows,
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            SettingsMetrics.sideInset,
            footer == null ? 0 : 10,
            SettingsMetrics.sideInset,
            SettingsMetrics.sectionGap,
          ),
          child: switch (footer) {
            final text? => Text(
              text,
              style: base.copyWith(
                fontSize: SettingsMetrics.detailSize,
                color: palette.onSurfaceMuted,
              ),
            ),
            null => const SizedBox.shrink(),
          },
        ),
      ],
    );
  }
}

/// A settings row: an optional [icon], the [title] with an optional
/// [detail] line under it, and an optional [trailing] at the end; [onTap]
/// makes the whole row a button.
class SettingsRow extends StatelessWidget {
  /// A row titled [title].
  const SettingsRow({
    required this.title,
    this.icon,
    this.leading,
    this.detail,
    this.trailing,
    this.onTap,
    super.key,
  });

  /// The row's name.
  final String title;

  /// The glyph before the name.
  final IconData? icon;

  /// A picture before the name, in the glyph's place.
  final Widget? leading;

  /// A second line under the name.
  final String? detail;

  /// What sits at the end (a switch, a value).
  final Widget? trailing;

  /// What a tap on the row does; null for none.
  final VoidCallback? onTap;

  Widget? _leading(ChromePalette palette) => switch ((leading, icon)) {
    (final leading?, _) => leading,
    (null, final icon?) => Icon(icon, size: 24, color: palette.onSurfaceMuted),
    (null, null) => null,
  };

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: SettingsMetrics.rowHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SettingsMetrics.sideInset,
          vertical: 8,
        ),
        child: Row(
          children: [
            if (_leading(palette) case final leading?) ...[
              SizedBox(
                width:
                    SettingsMetrics.iconTextInset - SettingsMetrics.sideInset,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: leading,
                ),
              ),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: base.copyWith(
                      fontSize: SettingsMetrics.textSize,
                      color: palette.onSurface,
                    ),
                  ),
                  if (detail case final detail?)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        detail,
                        style: base.copyWith(
                          fontSize: SettingsMetrics.detailSize,
                          color: palette.onSurfaceMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing case final trailing?) ...[
              const SizedBox(width: 12),
              trailing,
            ],
          ],
        ),
      ),
    );
    return switch (onTap) {
      final onTap? => Semantics(
        button: true,
        child: ChromeInk(
          color: palette.onSurface.withAlpha(0x0F),
          onTap: onTap,
          child: row,
        ),
      ),
      null => row,
    };
  }
}

/// A glyph button at a settings row's end (remove, more), named [label] to
/// assistive technology; a null [onTap] mutes it.
class SettingsRowButton extends StatelessWidget {
  /// A button drawing [icon], in [color] (muted when null).
  const SettingsRowButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    super.key,
  });

  /// The glyph.
  final ChromeIconId icon;

  /// What the button is called.
  final String label;

  /// What a tap does; null while it takes none.
  final VoidCallback? onTap;

  /// The glyph's colour while the button takes a tap.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: ChromeInk(
        color: ChromeButtonInks.pressOf(palette),
        hoverColor: ChromeButtonInks.hoverOf(palette),
        circleRadius: 20,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: ChromeIcon(
            icon,
            color: switch (onTap) {
              null => palette.onSurfaceMuted,
              _ => color ?? palette.onSurfaceMuted,
            },
          ),
        ),
      ),
    );
  }
}

/// A settings row with a switch at its end; a tap anywhere on the row
/// flips it.
class SettingsSwitchRow extends StatelessWidget {
  /// A row titled [title] showing [value].
  const SettingsSwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.detail,
    super.key,
  });

  /// The row's name.
  final String title;

  /// A second line under the name.
  final String? detail;

  /// Whether the switch is on.
  final bool value;

  /// Called with the new value.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return MergeSemantics(
      child: SettingsRow(
        title: title,
        detail: detail,
        onTap: () => onChanged(!value),
        trailing: Switch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: palette.accent,
          activeThumbColor: palette.onAccent,
        ),
      ),
    );
  }
}

/// A slider over whole steps from [min] to [max], its value at the end.
class SettingsSliderRow extends StatelessWidget {
  /// A slider at [value].
  const SettingsSliderRow({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.semanticLabel,
    super.key,
  });

  /// The value shown.
  final double value;

  /// The least value.
  final double min;

  /// The greatest value.
  final double max;

  /// Called with each whole step the thumb reaches.
  final ValueChanged<double> onChanged;

  /// What the slider is called to assistive technology.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return SizedBox(
      height: SettingsMetrics.rowHeight,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: 6,
          end: SettingsMetrics.sideInset,
        ),
        child: Row(
          children: [
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: palette.accent,
                  inactiveTrackColor: palette.separator,
                  thumbColor: palette.accent,
                  overlayColor: palette.accent.withValues(alpha: 0.12),
                  trackHeight: 3,
                ),
                child: Slider(
                  value: value,
                  min: min,
                  max: max,
                  divisions: (max - min).round(),
                  semanticFormatterCallback: (value) =>
                      '$semanticLabel ${value.round()}',
                  onChanged: onChanged,
                ),
              ),
            ),
            SizedBox(
              width: 28,
              child: Text(
                '${value.round()}',
                textAlign: TextAlign.end,
                style: base.copyWith(
                  fontSize: SettingsMetrics.textSize,
                  color: palette.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row of choices, one of them [selected]: stadium chips that wrap.
class SettingsChoiceRow<T> extends StatelessWidget {
  /// Choices [choices], [labelOf] naming each.
  const SettingsChoiceRow({
    required this.choices,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    super.key,
  });

  /// The choices, in order.
  final List<T> choices;

  /// The chosen one.
  final T selected;

  /// The words on a chip.
  final String Function(T choice) labelOf;

  /// Called with the chip tapped.
  final ValueChanged<T> onSelected;

  /// Key of the chip of [choice], for a test to tap.
  static ValueKey<String> chipKey(Object? choice) =>
      ValueKey<String>('settings-choice-$choice');

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SettingsMetrics.sideInset,
        4,
        SettingsMetrics.sideInset,
        12,
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final choice in choices)
            Semantics(
              key: chipKey(choice),
              button: true,
              selected: choice == selected,
              child: ChromeInk(
                color: palette.onSurface.withAlpha(0x14),
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                onTap: () => onSelected(choice),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 44),
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: choice == selected
                        ? palette.accent
                        : palette.surfaceRaised,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                  ),
                  child: Text(
                    labelOf(choice),
                    style: base.copyWith(
                      fontSize: 14,
                      color: choice == selected
                          ? palette.onAccent
                          : palette.onSurface,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
