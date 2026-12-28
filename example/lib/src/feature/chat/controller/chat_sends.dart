import 'package:attach_model/attach_model.dart';
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:content_model/content_model.dart' show PastedMedia;
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter/widgets.dart' show Rect;
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// Sending in one chat, whether its messages are there yet or not: what goes
/// before they are is on its way, and its row comes with them
/// ([OutboxChat.sendText]).
///
/// A refused send is denied, any other quiet; each accepted one starts slow
/// mode's wait and is heard by the sent listeners. After [dispose] it is quiet
/// and does nothing.
final class ChatSends {
  /// Sends through [outbox] by [rights].
  ChatSends({
    required OutboxChat outbox,
    required ChatCapabilitiesBinding rights,
  }) : _outbox = outbox,
       _rights = rights;

  final OutboxChat _outbox;
  final ChatCapabilitiesBinding _rights;
  bool _closed = false;

  static const ChatActionOutcome _quiet = ChatActionOutcome.quiet();

  /// Whether the chat's list shows its newest message; null with no list.
  bool Function()? atBottom;

  final List<VoidCallback> _$sentListeners = [];

  /// Hears each send the outbox accepted. Adding one [listener] twice adds it
  /// once.
  void addSentListener(VoidCallback listener) {
    if (_closed || _$sentListeners.contains(listener)) return;
    _$sentListeners.add(listener);
  }

  /// Stops [listener] hearing the sends.
  void removeSentListener(VoidCallback listener) =>
      _$sentListeners.remove(listener);

  /// Sends what the composer produced: its body, and its link preview and
  /// `invertMedia` as the message's payload, which the bubbles read as a
  /// received message's.
  Future<ChatActionOutcome> sendComposed(ChatOutgoingMessage message) async =>
      sendText(message.body, payload: message.toJson()..remove('body'));

  /// Sends [text] as one send of the chat, its row shown at once: in slow
  /// mode the next send waits an interval. [payload] is the rest of the
  /// message (its link preview, `invertMedia`).
  ChatActionOutcome sendText(
    String text, {
    Map<String, Object?> payload = const {},
  }) {
    if (_closed) return _quiet;
    final (sent, denied) = _hearingDenial(
      () => _outbox.sendText(text, extras: payload, atBottom: atBottom?.call()),
    );
    if (sent != null) _onSent();
    return denied ?? _quiet;
  }

  /// Sends the attach sheet's plan, [sends], each message at the platform's
  /// pace once its previews are read; completes once the last one is in.
  ///
  /// The items not in [prepared] are prepared from [sources] in their own
  /// jobs; [origins] are where the picker showed each item. A message shows
  /// its items as media, and its text is the caption. The first accepted
  /// starts slow mode's wait; a refused one denies the outcome.
  Future<ChatActionOutcome> sendPlanned(
    List<PlannedSend> sends, {
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  }) async {
    if (_closed) return _quiet;
    ChatActionOutcome? denied;
    void hear(OutboxNotice notice) => denied ??= _deniedOf(notice);
    var started = false;
    _outbox.addNoticeListener(hear);
    try {
      await _outbox.sendPlannedInTurn(
        sends,
        bodies: [for (final send in sends) _captionOf(send)],
        prepared: prepared,
        sources: sources,
        origins: origins,
        atBottom: () => _closed ? null : atBottom?.call(),
        onAccepted: (_) {
          if (started || _closed) return;
          started = true;
          _onSent();
        },
      );
    } finally {
      _outbox.removeNoticeListener(hear);
    }
    return denied ?? _quiet;
  }

  /// Sends [media] pasted into the composer.
  ChatActionOutcome sendPasted(List<PastedMedia> media) =>
      _closed ? _quiet : const ChatActionOutcome.notBuilt(NotBuilt.pastedMedia);

  // The text a message of [send] shows beside its items: its caption (an
  // album's on the item the plan put it on), empty without one.
  static String _captionOf(PlannedSend send) => switch (send) {
    PlannedSend$Single(:final caption) => caption?.plain ?? '',
    final PlannedSend$Group group => [
      for (var i = 0; i < group.items.length; i++) ?group.captionOf(i)?.plain,
    ].join('\n'),
    PlannedSend$Text(:final caption) => caption.plain,
  };

  // Runs [send], with the denial the outbox tells while it runs: a refused
  // send answers nothing but that.
  (T, ChatActionOutcome?) _hearingDenial<T>(T Function() send) {
    ChatActionOutcome? denied;
    void hear(OutboxNotice notice) => denied ??= _deniedOf(notice);
    _outbox.addNoticeListener(hear);
    try {
      return (send(), denied);
    } finally {
      _outbox.removeNoticeListener(hear);
    }
  }

  static ChatActionOutcome? _deniedOf(OutboxNotice notice) => switch (notice) {
    OutboxNotice$Denied(:final action, :final reason) =>
      ChatActionOutcome.denied(action, reason),
    _ => null,
  };

  void _onSent() {
    _rights.startInterval();
    for (final listener in List.of(_$sentListeners, growable: false)) {
      listener();
    }
  }

  /// Sends no more. Idempotent.
  void dispose() {
    _closed = true;
    _$sentListeners.clear();
  }
}
