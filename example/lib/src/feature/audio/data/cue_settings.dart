import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/notice_vibration_choice.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter/foundation.dart';

/// The user's two switches over every short sound and every haptic, how a
/// notice vibrates, and what raising the phone to the ear does.
typedef CueSwitches = ({
  StoredSetting<bool> sounds,
  StoredSetting<bool> haptics,
  StoredSetting<NoticeVibrationChoice> vibration,
  StoredSetting<bool> raiseToListen,
  StoredSetting<bool> raiseToSpeak,
});

/// What raising the phone to the ear does now.
typedef RaiseSwitches = ({bool toListen, bool toSpeak});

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

  /// Whether what plays goes to the earpiece at the ear; on until the user
  /// turns it off.
  static const SettingDeclaration<bool> raiseToListenSetting =
      SettingDeclaration(
        namespace: _namespace,
        key: 'raise_to_listen',
        codec: FlagCodec(on: 'on', off: 'off'),
        fallback: true,
      );

  /// Whether raising the phone also starts something; off until the user turns
  /// it on.
  static const SettingDeclaration<bool> raiseToSpeakSetting =
      SettingDeclaration(
        namespace: _namespace,
        key: 'raise_to_speak',
        codec: FlagCodec(on: 'on', off: 'off'),
        fallback: false,
      );

  static const RaiseSwitches _noRaise = (toListen: false, toSpeak: false);

  final ValueNotifier<RaiseSwitches> _$raise = ValueNotifier(_noRaise);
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

  /// What raising the phone does; nothing until it is read. Without listening
  /// there is no speaking.
  ValueListenable<RaiseSwitches> get raise => _$raise;

  /// Reads the switches from [storage].
  Future<void> load(KeyValueStore storage) async {
    final (sounds, haptics, vibration, raiseToListen, raiseToSpeak) = await (
      soundsSetting.load(storage),
      hapticsSetting.load(storage),
      vibrationSetting.load(storage),
      raiseToListenSetting.load(storage),
      raiseToSpeakSetting.load(storage),
    ).wait;
    final switches = (
      sounds: sounds,
      haptics: haptics,
      vibration: vibration,
      raiseToListen: raiseToListen,
      raiseToSpeak: raiseToSpeak,
    );
    if (_$isDisposed) return _free(switches);
    void raiseChanged() {
      final toListen = raiseToListen.value.value;
      _$raise.value = (
        toListen: toListen,
        toSpeak: toListen && raiseToSpeak.value.value,
      );
    }

    raiseToListen.value.addListener(raiseChanged);
    raiseToSpeak.value.addListener(raiseChanged);
    raiseChanged();
    _$switches.value = switches;
  }

  static void _free(CueSwitches switches) {
    switches.sounds.dispose();
    switches.haptics.dispose();
    switches.vibration.dispose();
    switches.raiseToListen.dispose();
    switches.raiseToSpeak.dispose();
  }

  /// Frees the switches. Idempotent.
  void dispose() {
    if (_$isDisposed) return;
    _$isDisposed = true;
    if (_$switches.value case final switches?) _free(switches);
    _$switches.dispose();
    _$raise.dispose();
  }
}
