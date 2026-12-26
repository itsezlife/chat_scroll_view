import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/common/util/server_return_watch.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/available_reactions_state.dart';
import 'package:content_model/content_model.dart' show ReactionsUnreachable;
import 'package:control/control.dart';
import 'package:flutter/foundation.dart';

/// Which reactions there are: the server's last answer, kept on the device,
/// until it answers again.
///
/// | The server | [available] | Asked again |
/// | --- | --- | --- |
/// | not asked, or slow | the last answer; none before the first | |
/// | answers | the answer, kept for the next launch | at the next launch |
/// | is not reached | the last answer | as it is reached again |
/// | refuses | the last answer | at the next launch |
///
/// One question at a time: another while one is out is dropped.
final class AvailableReactionsController
    extends StateController<AvailableReactionsState>
    with DroppableControllerHandler {
  /// The reactions of [server], its last answer [kept]; [reachable] says when
  /// a server that was not reached is worth asking again. [kept] is its maker's
  /// to dispose, later.
  AvailableReactionsController({
    required StoredSetting<AvailableReactions> kept,
    required AccountReactions server,
    required ValueListenable<bool> reachable,
  }) : _kept = kept,
       _server = server,
       super(initialState: const AvailableReactionsState.idle()) {
    _returns = ServerReturnWatch(reachable, _askAgain);
  }

  final StoredSetting<AvailableReactions> _kept;
  final AccountReactions _server;
  late final ServerReturnWatch _returns;

  /// The reactions there are, as last answered.
  ValueListenable<AvailableReactions> get available => _kept.value;

  /// Asks the server.
  Future<void> refresh() => handle(
    () async {
      setState(const AvailableReactionsState.processing(message: 'asking'));
      final answer = await _server.available();
      if (isDisposed) return;
      await _kept.set(answer);
      setState(const AvailableReactionsState.succeeded(message: 'answered'));
    },
    error: (error, stackTrace) async => setState(
      AvailableReactionsState.failed(message: 'threw', error: error),
    ),
    name: 'refresh',
  );

  void _askAgain() {
    if (state.error case ReactionsUnreachable()) unawaited(refresh());
  }

  @override
  void dispose() {
    _returns.dispose();
    super.dispose();
  }
}
