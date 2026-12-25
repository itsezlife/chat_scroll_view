import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/upload_transport_fake.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/lab/platform/process_kill.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/demo_transfers.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// The example's diagnostics op for the outbox debug panel.
enum OutboxDebugOp implements DiagnosticOp {
  /// The maintainer took a debug action (warning, so the journal writes it
  /// at once and it survives a kill): `action` is `killIn3s`,
  /// `cutNetwork`, `restoreNetwork`, `silenceServer`, `wakeServer` or
  /// `systemInterruption`, with the open chat.
  debugAction,
}

/// What the debug panel reads from, and does to, the transfer engine.
///
/// A seam rather than the engine itself: the panel's tests run over a fake
/// outbox, which opens no engine, and the engine cannot be told apart from
/// its snapshot in a test without running real jobs.
abstract interface class TransferDebugHooks {
  /// The hooks over [transfers]: [cut] is the switch the engine's
  /// connectivity and requests read (see [DemoTransfers.followNetwork]),
  /// and [transport] the in-process transport, failed while cut.
  factory TransferDebugHooks.engine(
    Transfers transfers, {
    required DemoNetworkCut cut,
    DemoUploadTransport? transport,
  }) = _EngineDebugHooks;

  /// The engine's state now; null when there is none.
  TransfersDebugSnapshot? snapshot();

  /// Cuts the engine's network ([cut] true) or gives it back.
  void cutNetwork({required bool cut});

  /// Acts as if the system ended the OS envelope now; answers how many
  /// jobs paused.
  int simulateSystemInterruption();
}

final class _EngineDebugHooks implements TransferDebugHooks {
  _EngineDebugHooks(this._transfers, {required this.cut, this.transport});

  final Transfers _transfers;
  final DemoNetworkCut cut;
  final DemoUploadTransport? transport;

  @override
  TransfersDebugSnapshot snapshot() => _transfers.debugSnapshot();

  @override
  void cutNetwork({required bool cut}) {
    transport?.offline = cut;
    this.cut.value = cut;
  }

  @override
  int simulateSystemInterruption() =>
      _transfers.debugSimulateSystemInterruption();
}

/// The debug panel's actions, headless: kill the process in 3 s, cut the
/// engine's network and give it back, silence the demo server while the
/// device keeps its network, and act out a system interruption.
///
/// Each action reports `debugAction` before it acts, at warning level, so
/// the journal writes it at once and a kill does not lose it. A burst of
/// taps on one action acts once: an action is ignored for [guardWindow]
/// after it ran. Made once for the app, so a kill asked for outlives the
/// panel that asked.
final class OutboxDebugActions {
  /// Actions over [engine] (none without one: the engine actions do
  /// nothing), exiting the process through [exit]. [serverSilent] is the
  /// demo connection's switch for a server that answers nothing (see
  /// `DemoConnection`); without one the silence action does nothing.
  OutboxDebugActions({
    required TransferDebugHooks? engine,
    ValueNotifier<bool>? serverSilent,
    VoidCallback exit = $killProcess,
    this.killDelay = const Duration(seconds: 3),
  }) : _engine = engine,
       _serverSilent = serverSilent,
       _exit = exit;

  /// How long a tapped action ignores further taps.
  static const Duration guardWindow = Duration(milliseconds: 600);

  final TransferDebugHooks? _engine;
  final ValueNotifier<bool>? _serverSilent;
  final VoidCallback _exit;

  /// How long after [killIn] the process ends.
  final Duration killDelay;

  /// The transfer engine's state now; null without an engine.
  TransfersDebugSnapshot? engineSnapshot() => _engine?.snapshot();

  /// Whether the panel has an engine to act on.
  bool get hasEngine => _engine != null;

  /// Whether a kill is due.
  ValueListenable<bool> get killPending => _$killPending;
  final ValueNotifier<bool> _$killPending = ValueNotifier(false);

  /// Whether the engine's network is cut.
  ValueListenable<bool> get networkCut => _$networkCut;
  final ValueNotifier<bool> _$networkCut = ValueNotifier(false);

  Timer? _$kill;
  final Map<_Guarded, Timer> _$guards = {};
  bool _$disposed = false;

  /// Ends the process [killDelay] from now, as the system would kill it.
  void killIn(ChatId chatId) {
    if (_$kill != null || !_admit(_Guarded.kill)) return;
    _report(chatId, 'killIn3s');
    _$kill = Timer(killDelay, _exit);
    _$killPending.value = true;
  }

  /// Calls off a pending kill.
  void cancelKill() {
    if (!_admit(_Guarded.kill)) return;
    _$kill?.cancel();
    _$kill = null;
    _$killPending.value = false;
  }

  /// Cuts the engine's network: its requests fail and it reads offline.
  void cutNetwork(ChatId chatId) => _setCut(chatId, cut: true);

  /// Gives the engine its network back.
  void restoreNetwork(ChatId chatId) => _setCut(chatId, cut: false);

  void _setCut(ChatId chatId, {required bool cut}) {
    final engine = _engine;
    if (engine == null || _$networkCut.value == cut) return;
    if (!_admit(_Guarded.network)) return;
    _report(chatId, cut ? 'cutNetwork' : 'restoreNetwork');
    engine.cutNetwork(cut: cut);
    _$networkCut.value = cut;
  }

  /// Whether the demo server answers nothing while the device keeps its
  /// network; null without the switch.
  ValueListenable<bool>? get serverSilent => _serverSilent;

  /// Silences the demo server ([silent] true): the device keeps its
  /// network, and the status reads connecting until a probe after
  /// [silent] false finds it again.
  void silenceServer(ChatId chatId, {required bool silent}) {
    final switch_ = _serverSilent;
    if (switch_ == null || switch_.value == silent) return;
    if (!_admit(_Guarded.server)) return;
    _report(chatId, silent ? 'silenceServer' : 'wakeServer');
    switch_.value = silent;
  }

  /// Acts as if the system ended the OS envelope now; answers how many
  /// jobs paused (0 when the tap was dropped or there is no engine).
  int simulateSystemInterruption(ChatId chatId) {
    final engine = _engine;
    if (engine == null || !_admit(_Guarded.interruption)) return 0;
    _report(chatId, 'systemInterruption');
    return engine.simulateSystemInterruption();
  }

  // An action runs when no tap ran it within [guardWindow]; a timer rather
  // than a clock, so the window runs on a test's fake time.
  bool _admit(_Guarded action) {
    if (_$disposed || _$guards.containsKey(action)) return false;
    _$guards[action] = Timer(guardWindow, () => _$guards.remove(action));
    return true;
  }

  static void _report(ChatId chatId, String action) =>
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.outbox,
        OutboxDebugOp.debugAction,
        correlation: ChatCorrelation(chatId: chatId),
        fields: () => {'action': action},
      );

  /// Cancels a pending kill and the guards. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$kill?.cancel();
    _$kill = null;
    for (final guard in _$guards.values) {
      guard.cancel();
    }
    _$guards.clear();
    _$killPending.dispose();
    _$networkCut.dispose();
  }
}

enum _Guarded { kill, network, server, interruption }
