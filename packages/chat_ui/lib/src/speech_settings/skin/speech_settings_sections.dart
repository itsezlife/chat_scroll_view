import 'package:chat_ui/src/header/header_tap_guard.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_language_tile.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_privacy_surface.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_settings_rows.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_settings_slots.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_settings_style.dart';
import 'package:chat_ui/src/speech_settings/speech_language_row.dart';
import 'package:chat_ui/src/speech_settings/speech_privacy.dart';
import 'package:chat_ui/src/speech_settings/speech_settings_controller.dart';
import 'package:chat_ui/src/speech_settings/speech_settings_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// The points of the privacy text, where the host has its own.
typedef SpeechPrivacyPointsOf =
    List<SpeechPrivacyPoint> Function(
      BuildContext context,
      SpeechSettingsState state,
    );

/// The speech settings: everything a [SpeechSettingsController] has to show,
/// in sections, for a page of the host's that scrolls.
///
/// A host draws any part itself ([slots]), changes any size, colour or glyph
/// ([style]), or lays out the rows alone: each is a widget of its own over a
/// [SpeechSettingsView].
///
/// Nothing is deleted without the user's yes, and the privacy text opens only
/// where they ask for it.
class SpeechSettingsSections extends StatefulWidget {
  /// The sections of [settings].
  const SpeechSettingsSections({
    required this.settings,
    this.style = const SpeechSettingsStyle(),
    this.slots = const SpeechSettingsSlots(),
    this.origin = SpeechModelOrigin.publicRepository,
    this.privacyPoints,
    this.openedAt,
    super.key,
  });

  /// What they show and change; the host's to dispose of.
  final SpeechSettingsController settings;

  /// How they look.
  final SpeechSettingsStyle style;

  /// The parts the host draws.
  final SpeechSettingsSlots slots;

  /// Where the models come from, for what the privacy text says.
  final SpeechModelOrigin origin;

  /// The host's own points of the privacy text; null for the stock ones.
  final SpeechPrivacyPointsOf? privacyPoints;

  /// The language they were opened for: its row is brought into view and lit.
  final SpokenLanguage? openedAt;

  @override
  State<SpeechSettingsSections> createState() => _SpeechSettingsSectionsState();
}

class _SpeechSettingsSectionsState extends State<SpeechSettingsSections> {
  // One surface at a time: a double tap asks once.
  final HeaderTapGuard _guard = HeaderTapGuard();

  void _openPrivacy() => _guard.run(() {
    final state = widget.settings.state.value;
    return SpeechPrivacySurface.open(
      context,
      style: widget.style,
      mayLeaveDevice: state.mayLeaveDevice,
      points:
          widget.privacyPoints?.call(context, state) ??
          SpeechPrivacyPoint.of(
            context,
            style: widget.style,
            mayLeaveDevice: state.mayLeaveDevice,
            origin: widget.origin,
          ),
    );
  });

  void _ask(SpeechDeletion? deletion) {
    if (deletion == null) return;
    if (!widget.settings.policy.asksToDelete) {
      widget.settings.delete(deletion);
      return;
    }
    _guard.run(() async {
      final strings = ChromeStringsScope.of(context);
      final speech = strings.speech!;
      String listed(List<SpokenLanguage> languages) =>
          SpeechLanguageWords.listOf(
            strings,
            languages,
            named: widget.settings.policy.namesAtMost,
          );
      final isSure = await ChromeAlert.show(
        context,
        title: switch (deletion) {
          SpeechDeletion$Language(:final language) => speech.deleteTitle(
            SpeechLanguageWords.nameOf(strings, language),
          ),
          SpeechDeletion$All() => speech.deleteAllTitle,
        },
        message: switch (deletion) {
          SpeechDeletion$Language(:final others) => speech.deleteText(
            others.isEmpty ? null : listed(others),
          ),
          SpeechDeletion$All(:final languages) => speech.deleteAllText(
            listed(languages),
          ),
        },
        confirm: speech.delete,
        cancel: speech.cancel,
      );
      if (isSure ?? false) widget.settings.delete(deletion);
    });
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<SpeechSettingsState>(
        valueListenable: widget.settings.state,
        builder: (context, state, _) => _sections(
          context,
          SpeechSettingsView(
            settings: widget.settings,
            state: state,
            style: widget.style,
            colors: widget.style.colors(ChromeThemeScope.paletteOf(context)),
            openPrivacy: _openPrivacy,
            askToDelete: (language) =>
                _ask(widget.settings.deletionOf(language)),
            askToDeleteAll: () => _ask(widget.settings.deletionOfAll()),
          ),
        ),
      );

  Widget _sections(BuildContext context, SpeechSettingsView view) {
    final strings = ChromeStringsScope.speechOf(context);
    final parts = view.state.parts;
    final slots = widget.slots;
    Widget part(SpeechSettingsPartBuilder? slot, Widget stock) =>
        slot?.call(context, view, stock) ?? stock;
    Widget section({
      required List<Widget> rows,
      String? title,
      String? footer,
    }) =>
        slots.section?.call(
          context,
          view,
          rows: rows,
          title: title,
          footer: footer,
        ) ??
        SpeechSettingsSection(
          view: view,
          rows: rows,
          title: title,
          footer: footer,
        );
    final hasLanguages = parts.contains(SpeechSettingsPart.languages);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section(rows: [part(slots.privacy, SpeechPrivacyRow(view: view))]),
        if (parts.contains(SpeechSettingsPart.liveText))
          section(rows: [part(slots.liveText, SpeechLiveTextRow(view: view))]),
        // What a server hears needs no language here, so it stands over a
        // list that is long.
        if (parts.contains(SpeechSettingsPart.place))
          section(
            title: strings.placeTitle,
            footer: strings.placeHint,
            rows: [
              for (final place in SpeechPlace.values)
                _place(context, view, place),
            ],
          ),
        section(
          title: strings.languagesTitle,
          footer: hasLanguages ? strings.languagesHint : null,
          rows: [
            if (parts.contains(SpeechSettingsPart.detection))
              part(slots.detection, SpeechDetectionRow(view: view)),
            if (_noticeOf(strings, parts) case final notice?)
              part(slots.notice, _notice(view, strings, notice)),
            if (hasLanguages)
              for (final row in view.state.languages)
                KeyedSubtree(
                  key: SpeechLanguageTile.keyOf(row.language),
                  child: _language(context, view, row),
                ),
          ],
        ),
        if (view.state.canDeleteAll)
          section(
            rows: [part(slots.deleteAll, SpeechDeleteAllRow(view: view))],
          ),
      ],
    );
  }

  Widget _place(
    BuildContext context,
    SpeechSettingsView view,
    SpeechPlace place,
  ) {
    final stock = SpeechPlaceRow(view: view, place: place);
    return widget.slots.place?.call(context, view, place, stock) ?? stock;
  }

  Widget _language(
    BuildContext context,
    SpeechSettingsView view,
    SpeechLanguageRow row,
  ) {
    final stock = SpeechLanguageTile(
      view: view,
      row: row,
      slots: widget.slots,
      isOpenedAt: widget.openedAt?.isSameBase(row.language) ?? false,
    );
    return widget.slots.language?.call(context, view, row, stock) ?? stock;
  }

  static String? _noticeOf(
    SpeechStrings strings,
    Set<SpeechSettingsPart> parts,
  ) => switch (parts) {
    _ when parts.contains(SpeechSettingsPart.looking) => strings.looking,
    _ when parts.contains(SpeechSettingsPart.listFailed) => strings.listFailed,
    _ when parts.contains(SpeechSettingsPart.unavailable) =>
      strings.unavailable,
    _ => null,
  };

  Widget _notice(SpeechSettingsView view, SpeechStrings strings, String words) {
    final parts = view.state.parts;
    final isFailed = parts.contains(SpeechSettingsPart.listFailed);
    final tile = SpeechSettingsTile(
      view: view,
      words: words,
      color: view.colors.second,
      leading: parts.contains(SpeechSettingsPart.looking)
          ? ChromeSpinner(
              extent: view.style.markSize,
              strokeWidth: view.style.ringStroke,
              inset: view.style.ringStroke / 2,
              color: view.colors.accent,
            )
          : null,
      second: isFailed
          ? Text(strings.retry, style: TextStyle(color: view.colors.accent))
          : null,
      onTap: isFailed ? view.settings.refresh : null,
    );
    return isFailed ? Semantics(button: true, child: tile) : tile;
  }
}
