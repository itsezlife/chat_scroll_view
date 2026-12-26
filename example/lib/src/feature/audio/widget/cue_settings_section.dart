import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:flutter/widgets.dart';

/// The settings page's section of the app's short sounds and haptics: a
/// switch over each, the haptics' only on a device that has them.
class CueSettingsSection extends StatelessWidget {
  /// The section over [audio]'s switches; nothing until they are read.
  const CueSettingsSection({required this.audio, super.key});

  /// Whose switches they are.
  final AppAudio audio;

  /// Key of the sounds' row.
  static const ValueKey<String> soundsKey = ValueKey<String>(
    'settings-cue-sounds',
  );

  /// Key of the haptics' row.
  static const ValueKey<String> hapticsKey = ValueKey<String>(
    'settings-cue-haptics',
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ValueListenableBuilder(
      valueListenable: audio.settings.switches,
      builder: (context, switches, _) => switch (switches) {
        (:final sounds, :final haptics) => SettingsSection(
          title: l10n.cuesSection,
          rows: [
            _row(
              soundsKey,
              sounds,
              title: l10n.cuesSounds,
              detail: l10n.cuesSoundsDetail,
            ),
            if (audio.vibrates)
              _row(
                hapticsKey,
                haptics,
                title: l10n.cuesHaptics,
                detail: l10n.cuesHapticsDetail,
              ),
          ],
        ),
        null => const SizedBox.shrink(),
      },
    );
  }

  static Widget _row(
    ValueKey<String> key,
    StoredSetting<bool> setting, {
    required String title,
    required String detail,
  }) => ValueListenableBuilder(
    valueListenable: setting.value,
    builder: (context, isOn, _) => SettingsSwitchRow(
      key: key,
      title: title,
      detail: detail,
      value: isOn,
      onChanged: (on) => unawaited(setting.set(on)),
    ),
  );
}
