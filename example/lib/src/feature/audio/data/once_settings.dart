import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter/foundation.dart';

/// The user's settings of what is played once, as the device keeps them.
///
/// It tells when [ownCounts] was read and when [countsOwn] changed. Until they
/// are read they are as they come.
final class OnceSettings extends ChangeNotifier {
  /// The settings, not read yet; [load] reads them.
  OnceSettings();

  /// Whether what the user sent to be opened once is opened by their own
  /// playing it, as it never is otherwise: for trying it out without another
  /// device.
  static const SettingDeclaration<bool> ownCountsSetting = SettingDeclaration(
    namespace: 'once_settings',
    key: 'own_counts',
    codec: FlagCodec(on: 'on', off: 'off'),
    fallback: false,
  );

  bool _$isDisposed = false;

  /// The switch; null until it is read.
  StoredSetting<bool>? get ownCounts => _$ownCounts;
  StoredSetting<bool>? _$ownCounts;

  /// Whether the user's own playing counts now.
  bool get countsOwn => _$ownCounts?.value.value ?? ownCountsSetting.fallback;

  /// Reads the settings from [storage].
  Future<void> load(KeyValueStore storage) async {
    final ownCounts = await ownCountsSetting.load(storage);
    if (_$isDisposed) return ownCounts.dispose();
    ownCounts.value.addListener(notifyListeners);
    _$ownCounts = ownCounts;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_$isDisposed) return;
    _$isDisposed = true;
    _$ownCounts?.dispose();
    super.dispose();
  }
}
