import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/services.dart';

/// The [ChatPreImeBackNative] over a [MethodChannel].
///
/// [acquire] / [release] toggle the Activity intercept. Incoming `onBack`
/// is forwarded to [ChatPreImeBackBinding.handleNativeBack]. A missing
/// native implementation (desktop, tests) is a no-op so Dart overlay
/// back still works.
final class ChatPreImeBackNative$Channel implements ChatPreImeBackNative {
  /// Creates an adapter on [channel].
  ChatPreImeBackNative$Channel({MethodChannel? channel, this.onBack})
    : _channel = channel ?? const MethodChannel(_channelName) {
    _channel.setMethodCallHandler(_onMethodCall);
  }

  static const String _channelName = 'chat_scroll_view_example/pre_ime_back';

  /// Told of each Back claimed before the IME (the scroll lab's tape).
  final void Function()? onBack;

  final MethodChannel _channel;

  @override
  Future<void> acquire() => _invoke('acquire');

  @override
  Future<void> release() => _invoke('release');

  Future<void> _invoke(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // Desktop / tests: overlay back remains.
    }
  }

  Future<bool> _onMethodCall(MethodCall call) async {
    if (call.method == 'onBack') {
      onBack?.call();
      return ChatPreImeBackBinding.handleNativeBack();
    }
    throw MissingPluginException(call.method);
  }

  /// Makes the app's adapter the one [ChatPreImeBackBinding] drives.
  static void bind({void Function()? onBack}) => ChatPreImeBackBinding.native =
      ChatPreImeBackNative$Channel(onBack: onBack);
}
