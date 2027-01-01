import 'package:chat_ui/src/speech_settings/skin/speech_settings_style.dart';
import 'package:chat_ui/src/speech_settings/speech_language_row.dart';
import 'package:chat_ui/src/speech_settings/speech_settings_controller.dart';
import 'package:chat_ui/src/speech_settings/speech_settings_state.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// What a part of the speech settings is built from.
@immutable
final class SpeechSettingsView {
  /// [state] of [settings] in [style].
  const SpeechSettingsView({
    required this.settings,
    required this.state,
    required this.style,
    required this.colors,
    required this.openPrivacy,
    required this.askToDelete,
    required this.askToDeleteAll,
  });

  /// Takes what the user does.
  final SpeechSettingsController settings;

  /// What there is now.
  final SpeechSettingsState state;

  /// How it looks.
  final SpeechSettingsStyle style;

  /// Its colours in the theme it stands in.
  final SpeechSettingsColors colors;

  /// Opens the privacy text, once at a time.
  final VoidCallback openPrivacy;

  /// Deletes a language, once the user has said yes.
  final ValueChanged<SpokenLanguage> askToDelete;

  /// Deletes every language, once the user has said yes.
  final VoidCallback askToDeleteAll;
}

/// Draws a part in place of [stock], which may be used in it.
typedef SpeechSettingsPartBuilder =
    Widget Function(
      BuildContext context,
      SpeechSettingsView view,
      Widget stock,
    );

/// Draws the row of [row], or a part of it, in place of [stock].
typedef SpeechLanguagePartBuilder =
    Widget Function(
      BuildContext context,
      SpeechSettingsView view,
      SpeechLanguageRow row,
      Widget stock,
    );

/// Draws the row that has recordings heard at [place], in place of [stock].
typedef SpeechPlacePartBuilder =
    Widget Function(
      BuildContext context,
      SpeechSettingsView view,
      SpeechPlace place,
      Widget stock,
    );

/// Lays out [rows] as a section, [title] over them and [footer] under them.
typedef SpeechSettingsSectionBuilder =
    Widget Function(
      BuildContext context,
      SpeechSettingsView view, {
      required List<Widget> rows,
      String? title,
      String? footer,
    });

/// The parts of the speech settings a host draws itself; null keeps the stock
/// one.
@immutable
final class SpeechSettingsSlots {
  /// Slots for the given parts.
  const SpeechSettingsSlots({
    this.section,
    this.privacy,
    this.liveText,
    this.detection,
    this.language,
    this.mark,
    this.control,
    this.notice,
    this.deleteAll,
    this.place,
  });

  /// A section, as the host lays out its other settings.
  final SpeechSettingsSectionBuilder? section;

  /// The row of what becomes of speech.
  final SpeechSettingsPartBuilder? privacy;

  /// The switch of writing a recording down while it is made.
  final SpeechSettingsPartBuilder? liveText;

  /// The choice of no language.
  final SpeechSettingsPartBuilder? detection;

  /// A language.
  final SpeechLanguagePartBuilder? language;

  /// What tells that a language is chosen.
  final SpeechLanguagePartBuilder? mark;

  /// What fetches a language, stops it, and shows how far it is.
  final SpeechLanguagePartBuilder? control;

  /// The line in place of a list that is not here, or cannot be.
  final SpeechSettingsPartBuilder? notice;

  /// Deleting every language.
  final SpeechSettingsPartBuilder? deleteAll;

  /// The device, or the server.
  final SpeechPlacePartBuilder? place;
}
