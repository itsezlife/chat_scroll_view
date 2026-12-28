import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:mpx_capture/mpx_capture.dart';

/// The camera round videos were last recorded with, over a restart: one for
/// the device, whatever the chat and whoever uses it.
///
/// It is read as the first round video starts, not before.
final class LastRoundCamera implements RoundCameraMemory {
  /// The camera kept in [storage].
  LastRoundCamera(KeyValueStore storage) : _storage = storage;

  static const SettingDeclaration<CameraFacing?> _setting = SettingDeclaration(
    namespace: 'round_video',
    key: 'last_camera',
    codec: EnumNameCodec(CameraFacing.values),
    fallback: null,
  );

  final KeyValueStore _storage;
  late final Future<StoredSetting<CameraFacing?>> _kept = _setting.load(
    _storage,
  );

  @override
  Future<CameraFacing?> read() async => (await _kept).value.value;

  @override
  Future<void> write(CameraFacing camera) async => (await _kept).set(camera);
}
