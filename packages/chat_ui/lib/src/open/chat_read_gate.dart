import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Whether the chat is being read: the one answer a chat screen asks
/// before it moves its read mark (and counts what scrolls by as seen).
///
/// | App shown | Chat's route current | In preview | Being read |
/// | --- | --- | --- | --- |
/// | yes | yes | no | **yes** |
/// | yes | yes | yes | no |
/// | yes | no | any | no |
/// | no | any | any | no |
///
/// The route alone is not enough: a chat built in a card over the chat
/// list (a preview) sees the list's route, which is current, and would
/// mark everything it shows read. The preview's flag is a listenable (a
/// `ChatPreviewController`), so the gate opens by itself when the preview
/// expands into the real chat.
///
/// Notifies only when [value] changes; a screen moves its read mark up to
/// what is on screen then (what shows now is seen). A change made while
/// the frame builds (the route back on top, told in a screen's
/// `didChangeDependencies`) notifies after that frame: a read it moves
/// changes other screens (the chat list's counts), which cannot rebuild
/// in the middle of a build.
final class ChatReadGate extends ChangeNotifier
    implements ValueListenable<bool> {
  /// A gate with the app [appShown], the chat's route [routeCurrent], and
  /// [previewing] (none: not in preview).
  ChatReadGate({
    bool appShown = true,
    bool routeCurrent = true,
    ValueListenable<bool>? previewing,
  }) : _$appShown = appShown,
       _$routeCurrent = routeCurrent,
       _$previewing = previewing {
    previewing?.addListener(_update);
    _$value = _compute();
  }

  /// The rule, as the class table: being read only while the app is shown,
  /// the chat's route is current and it is not in preview.
  static bool rule({
    required bool appShown,
    required bool routeCurrent,
    required bool previewing,
  }) => appShown && routeCurrent && !previewing;

  bool _$appShown;
  bool _$routeCurrent;
  ValueListenable<bool>? _$previewing;
  late bool _$value;

  @override
  bool get value => _$value;

  /// Whether the app is shown (the lifecycle's show / hide).
  bool get appShown => _$appShown;
  set appShown(bool shown) {
    _$appShown = shown;
    _update();
  }

  /// Whether the chat's route is the top one.
  bool get routeCurrent => _$routeCurrent;
  set routeCurrent(bool current) {
    _$routeCurrent = current;
    _update();
  }

  /// The preview's flag, or null outside a preview.
  ValueListenable<bool>? get previewing => _$previewing;
  set previewing(ValueListenable<bool>? previewing) {
    if (identical(previewing, _$previewing)) return;
    _$previewing?.removeListener(_update);
    _$previewing = previewing?..addListener(_update);
    _update();
  }

  bool _compute() => rule(
    appShown: _$appShown,
    routeCurrent: _$routeCurrent,
    previewing: _$previewing?.value ?? false,
  );

  bool _$notifyPending = false;
  bool _$disposed = false;

  void _update() {
    final next = _compute();
    if (next == _$value) return;
    _$value = next;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      notifyListeners();
      return;
    }
    if (_$notifyPending) return;
    _$notifyPending = true;
    scheduler.addPostFrameCallback((_) {
      _$notifyPending = false;
      if (!_$disposed) notifyListeners();
    }, debugLabel: 'ChatReadGate.notify');
  }

  @override
  void dispose() {
    _$disposed = true;
    _$previewing?.removeListener(_update);
    super.dispose();
  }
}
