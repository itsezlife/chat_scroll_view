import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart' show NetworkClass;

/// The debug panel's switch that cuts the app's network: while [value] is
/// true everything that follows the device's network through [over] reads
/// none, and every request through [middleware] fails as a dropped connection
/// would.
///
/// The device keeps its network, so a check can cut it in the middle of an
/// upload and give it back.
final class NetworkCut extends ValueNotifier<bool> {
  /// A switch, off.
  NetworkCut() : super(false);

  /// The [device]'s network, none while the switch is on.
  ValueListenable<NetworkClass> over(ValueListenable<NetworkClass> device) =>
      _CutNetwork(device, this);

  /// Fails every request while the network is cut.
  HttpBytesMiddleware get middleware =>
      (inner) => (request, context) {
        if (value) throw http.ClientException('network cut (debug panel)');
        return inner(request, context);
      };
}

/// Told of a change of either, also one its own [value] does not show.
final class _CutNetwork implements ValueListenable<NetworkClass> {
  _CutNetwork(this._device, this._cut)
    : _changes = Listenable.merge([_device, _cut]);

  final ValueListenable<NetworkClass> _device;
  final ValueListenable<bool> _cut;
  final Listenable _changes;

  @override
  NetworkClass get value => _cut.value ? NetworkClass.none : _device.value;

  @override
  void addListener(VoidCallback listener) => _changes.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _changes.removeListener(listener);
}
