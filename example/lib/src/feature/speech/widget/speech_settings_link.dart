import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:chat_scroll_view_example/src/feature/speech/widget/speech_settings_page.dart';
import 'package:flutter/widgets.dart';

/// The settings page's way to the page of speech.
class SpeechSettingsLink extends StatelessWidget {
  /// The link to the page of [speech].
  const SpeechSettingsLink({required this.speech, super.key});

  /// What the page is of.
  final AppSpeech speech;

  /// Key of the row.
  static const ValueKey<String> rowKey = ValueKey('settings-speech');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsSection(
      title: l10n.settingsSpeechSection,
      rows: [
        SettingsRow(
          key: rowKey,
          title: l10n.speechTitle,
          detail: l10n.settingsSpeechDetail,
          onTap: () => unawaited(
            AppNavigator.push(context, SpeechSettingsPage.routeOf(speech)),
          ),
        ),
      ],
    );
  }
}
