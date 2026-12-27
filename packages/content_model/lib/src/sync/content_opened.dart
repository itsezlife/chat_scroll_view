import 'dart:async';

import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/diagnostics/chat_diagnostics.dart';
import 'package:content_model/src/diagnostics/chat_event.dart';
import 'package:content_model/src/sync/content_opened_policy.dart';
import 'package:content_model/src/sync/content_opened_report.dart';

/// Diagnostics operations of [ContentOpened]; ids are never in the fields.
enum ContentOpenedOp implements DiagnosticOp {
  /// The flag could not be written on the device: `messages`. The report
  /// goes on. Warning, with the error.
  markFailed,

  /// The report could not be kept: `messages`. The next play tells it again.
  /// Warning, with the error.
  reportFailed,
}

/// One message of a chat, as [ContentOpened] names it.
typedef OpenedMessage = ({CachedChatId chat, int id});

/// Turns a local play into the content opened flag, by a
/// [ContentOpenedPolicy]: marks the messages on the device when the policy
/// shows them at once, and reports them once each.
///
/// | A play tells | Effect |
/// | --- | --- |
/// | a moment before the policy's | nothing |
/// | the policy's moment, or a later one | marked (when shown at once) and reported |
/// | the same message again (a resume, a replay) | nothing |
/// | the user's own message, or one opened already | nothing: only its receiver opens it |
/// | a message whose report could not be kept | told again by the next play |
final class ContentOpened {
  /// Applies [policy], writing the flag with [mark] (the sync engine's
  /// `openedHere`), which gets when it was, by [now] (the server's clock as
  /// the device knows it), and telling [report].
  ContentOpened({
    required ContentOpenedPolicy policy,
    required Future<void> Function(CachedChatId chat, Set<int> ids, DateTime at)
    mark,
    required ContentOpenedReport report,
    DateTime Function() now = DateTime.now,
  }) : _policy = policy,
       _mark = mark,
       _report = report,
       _now = now;

  final ContentOpenedPolicy _policy;
  final Future<void> Function(CachedChatId chat, Set<int> ids, DateTime at)
  _mark;
  final DateTime Function() _now;
  final ContentOpenedReport _report;
  final Set<OpenedMessage> _$told = {};

  /// The play of [message] reached [moment].
  ///
  /// [incoming] is whether someone else sent it, [opened] whether its flag
  /// is set already. [copies] are the other incoming messages with the same
  /// media not opened yet, read only when the policy opens them too.
  ///
  /// Never fails: what goes wrong is a diagnostics event.
  Future<void> reached(
    ContentOpenedMoment moment,
    OpenedMessage message, {
    required bool incoming,
    required bool opened,
    Iterable<OpenedMessage> copies = const [],
  }) async {
    if (moment.index < _policy.moment.index) return;
    final fresh = <CachedChatId, Set<int>>{};
    for (final next in [
      if (incoming && !opened) message,
      if (_policy.opensCopies) ...copies,
    ]) {
      if (_$told.add(next)) (fresh[next.chat] ??= {}).add(next.id);
    }
    await Future.wait([
      for (final MapEntry(key: chat, value: ids) in fresh.entries)
        _open(chat, ids),
    ]);
  }

  Future<void> _open(CachedChatId chat, Set<int> ids) async {
    if (_policy.showsAtOnce) {
      try {
        await _mark(chat, ids, _now());
      } on Object catch (error, stackTrace) {
        _warn(ContentOpenedOp.markFailed, ids, error, stackTrace);
      }
    }
    try {
      await _report.opened(chat, ids);
    } on Object catch (error, stackTrace) {
      for (final id in ids) {
        _$told.remove((chat: chat, id: id));
      }
      _warn(ContentOpenedOp.reportFailed, ids, error, stackTrace);
    }
  }

  static void _warn(
    ContentOpenedOp op,
    Set<int> ids,
    Object error,
    StackTrace stackTrace,
  ) => ChatDiagnostics.current.emit(
    ChatEventLevel.warning,
    ChatEventCategory.media,
    op,
    fields: () => {'messages': ids.length},
    error: error,
    stackTrace: stackTrace,
  );
}
