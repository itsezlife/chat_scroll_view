import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/notice_vibration_choice.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter/foundation.dart';

/// The user's two switches over every short sound and every haptic, and how a
/// notice vibrates.
typedef CueSwitches = ({
  StoredSetting<bool> sounds,
  StoredSetting<bool> haptics,
  StoredSetting<NoticeVibrationChoice> vibration,
});

/// The [CueSwitches] as the device keeps them.
///
/// They are read without the first frame waiting, so there is a moment without
/// them. Nothing is heard or felt in it: what the user turned off must not
/// slip through because the app has just started.
final class CueSettings {
  /// The switches, not read yet; [load] reads them.
  CueSettings();

  static const String _namespace = 'cue_settings';

  /// Whether the app's short sounds are heard; on until the user turns them
  /// off.
  static const SettingDeclaration<bool> soundsSetting = SettingDeclaration(
    namespace: _namespace,
    key: 'sounds',
    codec: FlagCodec(on: 'on', off: 'off'),
    fallback: true,
  );

  /// Whether the app's haptics are felt; on until the user turns them off.
  static const SettingDeclaration<bool> hapticsSetting = SettingDeclaration(
    namespace: _namespace,
    key: 'haptics',
    codec: FlagCodec(on: 'on', off: 'off'),
    fallback: true,
  );

  /// How a notice vibrates; as the device does until the user chooses.
  static const SettingDeclaration<NoticeVibrationChoice> vibrationSetting =
      SettingDeclaration(
        namespace: _namespace,
        key: 'notice_vibration',
        codec: EnumNameCodec(NoticeVibrationChoice.values),
        fallback: NoticeVibrationChoice.standard,
      );

  final ValueNotifier<CueSwitches?> _$switches = ValueNotifier(null);
  bool _$isDisposed = false;

  /// The switches; null until they are read.
  ValueListenable<CueSwitches?> get switches => _$switches;

  /// Whether sounds are on now.
  bool get sounds => _$switches.value?.sounds.value.value ?? false;

  /// Whether haptics are on now.
  bool get haptics => _$switches.value?.haptics.value.value ?? false;

  /// How a notice vibrates now.
  NoticeVibrationChoice get vibration =>
      _$switches.value?.vibration.value.value ?? vibrationSetting.fallback;

  /// Reads the switches from [storage].
  Future<void> load(KeyValueStore storage) async {
    final (sounds, haptics, vibration) = await (
      soundsSetting.load(storage),
      hapticsSetting.load(storage),
      vibrationSetting.load(storage),
    ).wait;
    if (_$isDisposed) {
      sounds.dispose();
      haptics.dispose();
      vibration.dispose();
      return;
    }
    _$switches.value = (sounds: sounds, haptics: haptics, vibration: vibration);
  }

  /// Frees the switches. Idempotent.
  void dispose() {
    if (_$isDisposed) return;
    _$isDisposed = true;
    if (_$switches.value case (
      :final sounds,
      :final haptics,
      :final vibration,
    )) {
      sounds.dispose();
      haptics.dispose();
      vibration.dispose();
    }
    _$switches.dispose();
  }
}
