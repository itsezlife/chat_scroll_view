import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter/foundation.dart';

/// The user's two switches over every short sound and every haptic.
typedef CueSwitches = ({
  StoredSetting<bool> sounds,
  StoredSetting<bool> haptics,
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

  final ValueNotifier<CueSwitches?> _$switches = ValueNotifier(null);
  bool _$isDisposed = false;

  /// The switches; null until they are read.
  ValueListenable<CueSwitches?> get switches => _$switches;

  /// Whether sounds are on now.
  bool get sounds => _$switches.value?.sounds.value.value ?? false;

  /// Whether haptics are on now.
  bool get haptics => _$switches.value?.haptics.value.value ?? false;

  /// Reads the switches from [storage].
  Future<void> load(KeyValueStore storage) async {
    final (sounds, haptics) = await (
      soundsSetting.load(storage),
      hapticsSetting.load(storage),
    ).wait;
    if (_$isDisposed) {
      sounds.dispose();
      haptics.dispose();
      return;
    }
    _$switches.value = (sounds: sounds, haptics: haptics);
  }

  /// Frees the switches. Idempotent.
  void dispose() {
    if (_$isDisposed) return;
    _$isDisposed = true;
    if (_$switches.value case (:final sounds, :final haptics)) {
      sounds.dispose();
      haptics.dispose();
    }
    _$switches.dispose();
  }
}
