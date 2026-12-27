import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/notice_vibration_choice.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// The settings page's section of the app's short sounds and haptics: a
/// switch over each, how a notice vibrates, and what the phone at the ear
/// does; the haptics', the vibration's and the ear's only on a device that has
/// them.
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

  /// Key of the row of how a notice vibrates.
  static const ValueKey<String> vibrationKey = ValueKey<String>(
    'settings-notice-vibration',
  );

  /// Key of the row of what the phone at the ear plays.
  static const ValueKey<String> raiseToListenKey = ValueKey<String>(
    'settings-raise-to-listen',
  );

  /// Key of the row of what raising the phone starts.
  static const ValueKey<String> raiseToSpeakKey = ValueKey<String>(
    'settings-raise-to-speak',
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ValueListenableBuilder(
      valueListenable: audio.settings.switches,
      builder: (context, switches, _) => switch (switches) {
        (
          :final sounds,
          :final haptics,
          :final vibration,
          :final raiseToListen,
          :final raiseToSpeak,
        ) =>
          SettingsSection(
            title: l10n.cuesSection,
            rows: [
              _row(
                soundsKey,
                sounds,
                title: l10n.cuesSounds,
                detail: l10n.cuesSoundsDetail,
              ),
              if (audio.vibrates) ...[
                _row(
                  hapticsKey,
                  haptics,
                  title: l10n.cuesHaptics,
                  detail: l10n.cuesHapticsDetail,
                ),
                _vibration(context, vibration),
              ],
              if (audio.ear != null)
                _raise(context, raiseToListen, raiseToSpeak),
            ],
          ),
        null => const SizedBox.shrink(),
      },
    );
  }

  // One switch for both on a phone whose users know it so; else speaking is
  // offered to who listens.
  Widget _raise(
    BuildContext context,
    StoredSetting<bool> toListen,
    StoredSetting<bool> toSpeak,
  ) {
    final l10n = context.l10n;
    final isOne = audio.platform == SoundPlatform.ios;
    return ValueListenableBuilder(
      valueListenable: toListen.value,
      builder: (context, listens, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(
            raiseToListenKey,
            toListen,
            title: l10n.raiseToListen,
            detail: isOne
                ? l10n.raiseToListenBothDetail
                : l10n.raiseToListenDetail,
          ),
          if (listens && !isOne)
            _row(
              raiseToSpeakKey,
              toSpeak,
              title: l10n.raiseToSpeak,
              detail: l10n.raiseToSpeakDetail,
            ),
        ],
      ),
    );
  }

  Widget _vibration(
    BuildContext context,
    StoredSetting<NoticeVibrationChoice> setting,
  ) => ValueListenableBuilder(
    key: vibrationKey,
    valueListenable: setting.value,
    builder: (context, chosen, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsRow(title: context.l10n.cuesNoticeVibration),
        SettingsChoiceRow<NoticeVibrationChoice>(
          choices: [
            for (final choice in NoticeVibrationChoice.values)
              // One that waits for the ringer is never felt where the device
              // does not tell of it.
              if (choice != NoticeVibrationChoice.whenRingerSilent ||
                  audio.isRingerSilent != null)
                choice,
          ],
          selected: chosen,
          labelOf: (choice) => context.l10n.cuesNoticeVibrationOf(choice.name),
          onSelected: (choice) => unawaited(setting.set(choice)),
        ),
      ],
    ),
  );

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
