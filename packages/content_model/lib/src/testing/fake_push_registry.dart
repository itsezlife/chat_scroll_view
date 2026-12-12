import 'package:content_model/content_model.dart';

/// An in-memory [PushRegistry] for tests: [devices] by install id.
final class FakePushRegistry implements PushRegistry {
  /// The devices registered, by install id.
  final Map<String, PushDevice> devices = {};

  /// When non-null, every call fails with it.
  Exception? failure;

  @override
  Future<void> register(PushDevice device) async {
    if (failure case final failure?) throw failure;
    devices[device.deviceId] = device;
  }

  @override
  Future<void> unregister(String token) async {
    if (failure case final failure?) throw failure;
    devices.removeWhere((_, device) => device.token == token);
  }
}
