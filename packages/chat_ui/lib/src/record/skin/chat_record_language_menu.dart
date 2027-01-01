import 'dart:async';

import 'package:chat_ui/src/record/record_live_text_policy.dart';
import 'package:chat_ui/src/record/record_speech_words.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/record_transcript.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The rows of a menu of the languages of what is written down.
typedef ChatRecordLanguageEntries =
    List<ChromeMenuEntry> Function(BuildContext context, ChatRecordSkin skin);

/// The menu of the languages a recording or a dictation may be written in.
/// There is one at a time, and it goes with the choice it offers.
///
/// `ChatRecordTranscript` opens one from its chip, or from a hold on the
/// field; a host with a field of its own does the same.
final class ChatRecordLanguageMenu {
  /// The menu of [skin].
  ChatRecordLanguageMenu(this.skin, {this.look, this.entries}) {
    skin.transcript.addListener(_onTranscript);
  }

  /// Whose languages they are.
  final ChatRecordSkin skin;

  /// How it looks; null for [stockLook].
  ChromeMenuLook? look;

  /// Its rows; null for [entriesOf].
  ChatRecordLanguageEntries? entries;

  /// The classic popup over its anchor.
  static const ChromeMenuLook stockLook = ChromeMenuLook.classic(
    placement: ChromeMenuPlacement(
      side: ChromeMenuSide.above,
      align: ChromeMenuAlign.start,
    ),
  );

  BuildContext? _context;
  ChromeMenuHandle? _menu;

  /// Whether it is open.
  bool get isOpen => _menu != null;

  /// The stock rows: the languages with the one in use ticked; where a chip
  /// opens them also the choice of none, first, and the settings, last.
  static List<ChromeMenuEntry> entriesOf(
    BuildContext context,
    ChatRecordSkin skin,
  ) {
    final transcript = skin.transcript.value;
    final words = RecordSpeechWords.of(context);
    final speech = words.record.speech;
    if (transcript == null || speech == null) return const [];
    final record = skin.record;
    final ticked = transcript.tickedLanguage;
    final isChip = record.policy.liveText.language == RecordLanguageEntry.chip;
    return [
      if (isChip)
        ChromeMenuEntry.action(
          id: 'record-language-detect',
          label: speech.detectLanguage,
          checked: ticked == null,
          onSelected: () => record.pickLanguage(null),
        ),
      for (final language in transcript.languages)
        ChromeMenuEntry.action(
          id: 'record-language-${language.tag}',
          label: words.titleOf(language),
          checked: language == ticked,
          onSelected: () => record.pickLanguage(language),
        ),
      if (isChip &&
          transcript.actions.contains(RecordTranscriptAction.settings)) ...[
        const ChromeMenuEntry.gap(),
        ChromeMenuEntry.action(
          id: 'record-language-settings',
          label: speech.settings,
          icon: const ChromeIcon(ChromeIconId.settings),
          onSelected: record.openSpeechSettings,
        ),
      ],
    ];
  }

  /// Opens it over [anchor], a place on the screen; [byHold] when a press that
  /// is still down did, which [track] then follows. Nothing happens while it
  /// is open, or without a language to pick.
  void open(BuildContext context, Rect anchor, {bool byHold = false}) {
    if (isOpen || (skin.transcript.value?.languages.isEmpty ?? true)) return;
    final rows = (entries ?? entriesOf)(context, skin);
    if (rows.isEmpty) return;
    _context = context;
    final menu = _menu = ChromeMenu.show(
      context,
      anchor: anchor,
      entries: rows,
      look: look ?? stockLook,
      byHold: byHold,
      pinsOnLift: true,
    );
    unawaited(
      menu.closed.then((_) {
        if (identical(_menu, menu)) _menu = null;
      }),
    );
  }

  /// The press that opened it is at [position].
  void track(Offset position) => _menu?.track(position);

  /// The press that opened it was lifted.
  void release() => _menu?.release();

  /// The press that opened it is lost.
  void cancel() => _menu?.cancel();

  void _onTranscript() {
    final menu = _menu;
    final context = _context;
    if (menu == null || context == null) return;
    final transcript = skin.transcript.value;
    final canPick =
        transcript != null &&
        transcript.languages.isNotEmpty &&
        (transcript.opensLanguagesOnHold ||
            transcript.actions.contains(RecordTranscriptAction.language));
    if (!canPick || !context.mounted) return menu.close();
    final rows = (entries ?? entriesOf)(context, skin);
    if (rows.map(_tickOf).join() != _ticks) {
      _ticks = rows.map(_tickOf).join();
      menu.replaceEntries(rows);
    }
  }

  // The words come several times a second; the rows change only with them.
  String _ticks = '';

  static String _tickOf(ChromeMenuEntry row) => switch (row) {
    ChromeMenuAction(:final id, :final checked) => '$id:$checked;',
    ChromeMenuEntry() => ';',
  };

  /// Closes it with the field it belongs to.
  void dispose() {
    skin.transcript.removeListener(_onTranscript);
    // Its close asks for the page, which is on its way out in a dispose.
    if (_menu case final menu?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => menu.close());
    }
    _menu = null;
  }
}
