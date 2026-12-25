import 'package:chat_scroll_view_example/src/feature/settings/controller/cache_clear_state.dart';
import 'package:control/control.dart';

/// The clear of the device's copy of the chats' messages, for its row in
/// the settings. One clear at a time: another while one runs is dropped.
final class CacheClearController extends StateController<CacheClearState>
    with DroppableControllerHandler {
  /// Clears through [clear].
  CacheClearController({required Future<void> Function() clear})
    : _clear = clear,
      super(initialState: const CacheClearState.idle());

  final Future<void> Function() _clear;

  /// Drops the cache.
  Future<void> clear() => handle(
    () async {
      setState(const CacheClearState.processing(message: 'clearing'));
      await _clear();
      setState(const CacheClearState.succeeded(message: 'cleared'));
    },
    error: (error, stackTrace) async =>
        setState(CacheClearState.failed(message: 'threw', error: error)),
    name: 'clear',
  );
}
