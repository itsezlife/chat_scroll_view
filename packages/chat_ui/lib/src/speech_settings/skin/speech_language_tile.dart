import 'dart:async';

import 'package:chat_ui/src/speech_settings/skin/speech_language_control.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_settings_rows.dart';
import 'package:chat_ui/src/speech_settings/skin/speech_settings_slots.dart';
import 'package:chat_ui/src/speech_settings/speech_language_row.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// The words of a language in the settings.
abstract final class SpeechLanguageWords {
  /// The name of [language] in the middle of a sentence; its tag without one.
  static String nameOf(ChromeStrings strings, SpokenLanguage language) =>
      strings.media.languageName?.call(language.tag) ?? language.tag;

  /// The same at the start of one.
  static String titleOf(ChromeStrings strings, SpokenLanguage language) =>
      _capital(nameOf(strings, language));

  /// A way to write a language; the language itself where it has no name.
  static String variantOf(ChromeStrings strings, SpokenLanguage variant) =>
      _capital(
        strings.speech?.variantName?.call(variant.tag) ??
            nameOf(strings, variant),
      );

  /// [languages], of which at most [named] are named and the rest counted.
  static String listOf(
    ChromeStrings strings,
    List<SpokenLanguage> languages, {
    required int named,
  }) => strings.speech!.names([
    for (final language in languages.take(named)) nameOf(strings, language),
  ], languages.length > named ? languages.length - named : 0);

  /// The second line of [row]: how far it is, and how it is written.
  static String secondOf(ChromeStrings strings, SpeechLanguageRow row) {
    final speech = strings.speech!;
    final size = strings.media.size;
    return [
      switch (row.status) {
        SpeechLanguageStatus$Absent(size: final bytes) => size(bytes),
        SpeechLanguageStatus$Failed(size: final bytes) => speech.failed(
          size(bytes),
        ),
        SpeechLanguageStatus$Waiting() => speech.waiting,
        SpeechLanguageStatus$Downloading(:final download) => speech.downloading(
          size(download.received),
          size(download.total),
        ),
        SpeechLanguageStatus$Paused(:final download) => speech.paused(
          size(download.received),
          size(download.total),
        ),
        SpeechLanguageStatus$Unpacking() => speech.unpacking,
        SpeechLanguageStatus$Ready() => speech.ready,
        SpeechLanguageStatus$Outdated(size: final bytes) => speech.outdated(
          size(bytes),
        ),
      },
      if (row.variant case final variant?) variantOf(strings, variant),
    ].join(' · ');
  }

  static String _capital(String words) => words.isEmpty
      ? words
      : words.characters.first.toUpperCase() +
            words.characters.skip(1).toString();
}

/// A language: a tap on the row chooses it, its [SpeechLanguageControl]
/// fetches it, and a menu has the ways to write it and its deletion.
///
/// The menu opens from the button at the end and from a held press.
class SpeechLanguageTile extends StatefulWidget {
  /// The row of [row] in [view].
  const SpeechLanguageTile({
    required this.view,
    required this.row,
    this.slots = const SpeechSettingsSlots(),
    this.isOpenedAt = false,
    super.key,
  });

  /// What it is of.
  final SpeechSettingsView view;

  /// The language.
  final SpeechLanguageRow row;

  /// The parts the host draws.
  final SpeechSettingsSlots slots;

  /// Whether the settings were opened at this language: it is brought into
  /// view and lit for a moment, once.
  final bool isOpenedAt;

  /// The key of the row of [language].
  static ValueKey<String> keyOf(SpokenLanguage language) =>
      ValueKey('speech-language-${language.base.tag}');

  /// The key of the button of its menu.
  static ValueKey<String> menuKeyOf(SpokenLanguage language) =>
      ValueKey('speech-language-menu-${language.base.tag}');

  /// The key of its control.
  static ValueKey<String> controlKeyOf(SpokenLanguage language) =>
      ValueKey('speech-language-control-${language.base.tag}');

  @override
  State<SpeechLanguageTile> createState() => _SpeechLanguageTileState();
}

class _SpeechLanguageTileState extends State<SpeechLanguageTile>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ChromeMenuAnchorState> _menu = GlobalKey();
  late final AnimationController _light = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    if (!widget.isOpenedAt) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  @override
  void didUpdateWidget(SpeechLanguageTile old) {
    super.didUpdateWidget(old);
    // Said by assistive technology, since the focus is elsewhere by then.
    if (!old.row.isHere && widget.row.isHere) _tellReady();
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  Future<void> _show() async {
    if (!mounted) return;
    final style = widget.view.style;
    final speed = ChromeMotionScope.of(context).speed;
    _light
      ..duration = style.light
      ..value = 1;
    await Scrollable.ensureVisible(
      context,
      alignment: 0.3,
      duration: speed.scale(style.bringIn),
      curve: Curves.easeOut,
    );
    if (!mounted) return;
    // A light, not a movement: it goes out in its time under reduced motion.
    unawaited(_light.animateTo(0, duration: style.light, curve: Curves.easeIn));
  }

  void _tellReady() {
    final view = View.maybeOf(context);
    if (view == null) return;
    final strings = ChromeStringsScope.of(context);
    unawaited(
      SemanticsService.sendAnnouncement(
        view,
        strings.speech!.languageReady(
          SpeechLanguageWords.titleOf(strings, widget.row.language),
        ),
        Directionality.of(context),
      ),
    );
  }

  List<ChromeMenuEntry> _entries() {
    final SpeechLanguageTile(:view, :row) = widget;
    final strings = ChromeStringsScope.of(context);
    final speech = strings.speech!;
    return [
      if (row.variants.isNotEmpty) ...[
        ChromeMenuEntry.subheader(speech.variants),
        for (final variant in row.variants)
          ChromeMenuEntry.action(
            id: variant.tag,
            label: SpeechLanguageWords.variantOf(strings, variant),
            checked: variant == row.variant,
            onSelected: () => view.settings.pickVariant(variant),
          ),
      ],
      if (row.isDeletable) ...[
        if (row.variants.isNotEmpty) const ChromeMenuEntry.gap(),
        ChromeMenuEntry.action(
          id: 'delete',
          label: speech.delete,
          icon: const ChromeIcon(ChromeIconId.delete),
          destructive: true,
          onSelected: () => view.askToDelete(row.language),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final SpeechLanguageTile(:view, :row, :slots) = widget;
    final SpeechSettingsView(:style, :colors) = view;
    final strings = ChromeStringsScope.of(context);
    final hasMenu = row.variants.isNotEmpty || row.isDeletable;
    final hasControl = SpeechLanguageControl.isShownFor(row);
    final mark = SpeechMark(view: view, isChosen: row.isChosen);
    final control = SpeechLanguageControl(
      key: SpeechLanguageTile.controlKeyOf(row.language),
      view: view,
      row: row,
    );
    final controls = (hasControl ? 1 : 0) + (hasMenu ? 1 : 0);
    // The controls stand on the row, not in it: a press on one does not light
    // the whole row.
    final tile = Stack(
      alignment: AlignmentDirectional.centerEnd,
      children: [
        MergeSemantics(
          child: Semantics(
            button: true,
            checked: row.isChosen,
            child: SpeechSettingsTile(
              view: view,
              words: SpeechLanguageWords.titleOf(strings, row.language),
              second: Text(
                SpeechLanguageWords.secondOf(strings, row),
                style: switch (row.status) {
                  SpeechLanguageStatus$Failed() => TextStyle(
                    color: colors.danger,
                  ),
                  _ => null,
                },
              ),
              leading: slots.mark?.call(context, view, row, mark) ?? mark,
              trailing: SizedBox(
                width: controls == 0
                    ? 0
                    : controls * style.control + style.controlEnd - style.inset,
              ),
              onTap: () => view.settings.press(row.language),
            ),
          ),
        ),
        if (controls > 0)
          Padding(
            padding: EdgeInsetsDirectional.only(end: style.controlEnd),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasControl)
                  slots.control?.call(context, view, row, control) ?? control,
                if (hasMenu)
                  ChromeMenuAnchor(
                    key: _menu,
                    look: style.menu,
                    entries: _entries,
                    child: Semantics(
                      container: true,
                      button: true,
                      label: strings.speech!.more,
                      child: ChromeInk(
                        key: SpeechLanguageTile.menuKeyOf(row.language),
                        color: colors.press,
                        hoverColor: colors.hover,
                        circleRadius: style.control / 2,
                        onTap: () => unawaited(_menu.currentState?.open()),
                        child: SizedBox.square(
                          dimension: style.control,
                          child: Center(
                            child: ChromeIcon(
                              ChromeIconId.more,
                              size: style.controlGlyph,
                              color: colors.second,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
    return AnimatedBuilder(
      animation: _light,
      builder: (context, child) => ColoredBox(
        color: colors.lit.withValues(alpha: colors.lit.a * _light.value),
        child: child,
      ),
      // The menu stands at its button, which a held press on the row opens
      // too; the finger goes on to the row it wants.
      child: hasMenu
          ? GestureDetector(
              onLongPressStart: (_) =>
                  unawaited(_menu.currentState?.open(byHold: true)),
              onLongPressMoveUpdate: (details) =>
                  _menu.currentState?.track(details.globalPosition),
              onLongPressEnd: (_) => _menu.currentState?.release(),
              onLongPressCancel: () => _menu.currentState?.untrack(),
              onSecondaryTap: () => unawaited(_menu.currentState?.open()),
              child: tile,
            )
          : tile,
    );
  }
}
