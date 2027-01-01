import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page_frame.dart';
import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show SpokenLanguage;

/// The page of speech turned into text: its languages, their downloads and
/// what becomes of the sound.
class SpeechSettingsPage extends StatefulWidget {
  /// The page of [speech], at [language] where it was opened for one.
  const SpeechSettingsPage({required this.speech, this.language, super.key});

  /// What it shows and changes.
  final AppSpeech speech;

  /// The language it was opened for.
  final SpokenLanguage? language;

  /// The page's name, for the navigator.
  static const String name = 'speech-settings';

  /// Key of the back button.
  static const ValueKey<String> backKey = ValueKey('speech-settings-back');

  /// The route of the page.
  static Route<void> routeOf(AppSpeech speech, {SpokenLanguage? language}) =>
      AppPageRoute<void>(
        settings: const RouteSettings(name: name),
        builder: (context) =>
            SpeechSettingsPage(speech: speech, language: language),
      );

  @override
  State<SpeechSettingsPage> createState() => _SpeechSettingsPageState();
}

class _SpeechSettingsPageState extends State<SpeechSettingsPage> {
  SpeechSettingsController? _settings;
  bool _isMade = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isMade) return;
    _isMade = true;
    // What the user reads and types in comes first: the app's language, then
    // the device's.
    _settings = widget.speech.settings(
      preferred: [
        for (final locale in {
          Localizations.localeOf(context),
          ...WidgetsBinding.instance.platformDispatcher.locales,
        })
          SpokenLanguage(locale.languageCode),
      ],
    );
  }

  @override
  void dispose() {
    _settings?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.speechOf(context);
    return SettingsPageFrame(
      title: strings.title,
      backKey: SpeechSettingsPage.backKey,
      children: (context) => [
        if (_settings case final settings?)
          SpeechSettingsSections(settings: settings, openedAt: widget.language),
      ],
    );
  }
}
