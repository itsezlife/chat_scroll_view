import 'dart:async';
import 'dart:ui' show Rect;

import 'package:attach_model/attach_model.dart';
import 'package:chat_capabilities/chat_capabilities.dart'
    show CapabilityFeedback;
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_attachments.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outgoing_payload.dart';
import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
import 'package:mpx_transfer/mpx_transfer.dart';

/// A chat's outbox binding over the app's payload and edit.
typedef OutboxBinding = OutboxChatBinding<OutgoingPayload, MessageEdit>;

/// One chat of the app's outbox: its [binding], once the chat has a message
/// source, and what the app adds to it: the user's words and picked items as
/// messages, and what the open chat's server is told beside them.
///
/// [bind] hands it the chat's source once, on the chat's first open. It keeps
/// the source from then on, for the app's run, so the outbox's rows and the
/// sent messages are there when the chat opens again, and a send still in
/// flight has its rows to move while the chat is closed.
final class OutboxChat {
  /// The chat [chatId], sending as [session]'s user. [makeBinding] binds a
  /// source to the outbox; [actions] is the outbox's action log, and
  /// [messages] the account's server. [ownReceipts], asked at [bind], takes
  /// the read point the open chat's server tells where account sync does not
  /// run; null where it does, and the server's deliveries are account sync's
  /// too.
  OutboxChat({
    required this.chatId,
    required OutboxBinding Function(
      ChatDataSource source,
      DeliveryChat delivery,
    )
    makeBinding,
    required AccountMessages messages,
    required AccountSession session,
    required ChatActions actions,
    required OutgoingAttachments attachments,
    required OutgoingReceipts? Function() ownReceipts,
  }) : _makeBinding = makeBinding,
       _messages = messages,
       _session = session,
       _actions = actions,
       _attachments = attachments,
       _ownReceipts = ownReceipts;

  /// The chat.
  final ChatId chatId;

  final OutboxBinding Function(ChatDataSource source, DeliveryChat delivery)
  _makeBinding;
  final AccountMessages _messages;
  final AccountSession _session;
  final ChatActions _actions;
  final OutgoingAttachments _attachments;
  final OutgoingReceipts? Function() _ownReceipts;

  ChatDataSource? _$source;
  OutboxBinding? _$binding;

  /// The chat on the server, from [bind]; null where the server has nothing
  /// more to say of it.
  OpenChatRemote? _$remote;
  StreamSubscription<OutboxStoredMessage>? _$deliveries;
  void Function()? _$stopReadPoint;

  /// The chat's message source, once bound.
  ChatDataSource? get source => _$source;

  /// Whether [source] is the one this chat holds (and frees).
  bool holds(ChatDataSource source) => identical(source, _$source);

  /// The chat's binding, once bound; throws a [StateError] before.
  OutboxBinding get binding =>
      _$binding ??
      (throw StateError('Chat $chatId has no message source bound.'));

  // --- Notices ---------------------------------------------------------------

  final List<void Function(OutboxNotice notice)> _$noticeListeners = [];

  /// Adds [listener] to hear the chat's sends start and end, its refused
  /// sends and its ended edits. The chat needs no source yet: what an earlier
  /// run left sending may be answered before [bind].
  void addNoticeListener(void Function(OutboxNotice notice) listener) {
    if (!_$noticeListeners.contains(listener)) _$noticeListeners.add(listener);
  }

  /// Stops [listener].
  void removeNoticeListener(void Function(OutboxNotice notice) listener) =>
      _$noticeListeners.remove(listener);

  void _tell(OutboxNotice notice) {
    for (final listener in List.of(_$noticeListeners, growable: false)) {
      listener(notice);
    }
  }

  /// Where the outbox reports the chat's denials, bound or not.
  CapabilityFeedback get feedback => _$binding?.feedback ?? _$unboundFeedback;

  late final CapabilityFeedback _$unboundFeedback = CapabilityFeedback(
    onDenied: (action, reason) => _tell(OutboxNotice.denied(action, reason)),
  );

  /// The outbox's `onStatusChanged`, for this chat's messages. The binding
  /// tells a send's end itself; before [bind] there is no row to move, only
  /// the end to tell.
  void onStatusChanged(OutgoingMessage message) {
    if (_$binding case final binding?) return binding.onStatusChanged(message);
    switch (message.status) {
      case OutgoingStatus$Sent():
        _tell(OutboxNotice.sendPhase(message, OutboxSendPhase.sent));
      case OutgoingStatus$Failed():
        _tell(OutboxNotice.sendPhase(message, OutboxSendPhase.failed));
      case OutgoingStatus$Preparing() ||
          OutgoingStatus$Uploading() ||
          OutgoingStatus$Publishing() ||
          OutgoingStatus$Cancelled():
        break;
    }
  }

  // --- The binding -----------------------------------------------------------

  /// The binding, or null before [bind].
  OutboxBinding? get bindingOrNull => _$binding;

  /// Binds the chat to [source] on its first open; a later open passes the
  /// same one, from [source]. [delivery] is the kind of chat the marks of the
  /// user's messages follow, as this open knows it. The caller awaits the
  /// answered binding's `restore` before the chat's first send.
  OutboxBinding bind(
    ChatDataSource source, {
    DeliveryChat delivery = DeliveryChat.group,
  }) {
    if (_$binding case final binding?) {
      if (!holds(source)) {
        throw StateError('Chat $chatId is bound to another message source.');
      }
      return binding..delivery = delivery;
    }
    // Held once bound: a source the outbox refused stays the caller's.
    final binding = _$binding = _makeBinding(source, delivery)
      ..addSendPhaseListener(
        (message, phase) => _tell(OutboxNotice.sendPhase(message, phase)),
      )
      ..addDeniedListener(
        (action, reason) => _tell(OutboxNotice.denied(action, reason)),
      )
      ..addEditSettledListener(
        (settlement) => _tell(OutboxNotice.editSettled(settlement)),
      );
    _$source = source;
    // Before the restore puts any row in: the server counts on from the
    // history the source holds.
    final remote = _$remote = _messages.openChat(chatId, source);
    if ((remote, _ownReceipts()) case (final remote?, final receipts?)) {
      _$deliveries = remote.deliveries.listen(binding.deliver);
      final readPoint = remote.readPoint;
      void moved() {
        if (readPoint.value case final upTo?) {
          receipts.moveReadPoint(chatId, upTo);
        }
      }

      readPoint.addListener(moved);
      _$stopReadPoint = () => readPoint.removeListener(moved);
      moved();
    }
    return binding;
  }

  // --- Sending ---------------------------------------------------------------

  /// Sends [body] (its [extras] beside it) as a text message; null when the
  /// chat's capabilities refuse it. [atBottom] is whether the list shows its
  /// newest message now, null with no list open.
  OutgoingMessage? sendText(
    String body, {
    Map<String, Object?> extras = const {},
    bool? atBottom,
  }) => binding.send(
    PlannedSend.text(RichText.plain(body)),
    payload: (sentAt) => _payloadOf(body, sentAt, extras: extras),
    atBottom: atBottom,
  );

  /// Sends each of [sends], a send plan's, with the body its row shows
  /// ([bodies], one per send), the items' [prepared] files, the [sources]
  /// each item not prepared yet is prepared from in its publish job
  /// (`PublishSource.prepare`; the message's row and its local preview show
  /// meanwhile) and send [origins] (the picker's, by planned send), all of
  /// them now. Answers each message, or null for one the chat's capabilities
  /// refused. [sendPlannedInTurn] is the pick's own pace.
  List<OutgoingMessage?> sendPlanned(
    List<PlannedSend> sends, {
    required List<String> bodies,
    Map<AttachItemId, PreparedMedia> prepared = const {},
    Map<AttachItemId, PublishSource> sources = const {},
    List<List<Rect?>>? origins,
  }) {
    _checkBodies(sends, bodies);
    return [
      for (final (index, send) in sends.indexed)
        _sendNow(
          _staged(send, bodies[index], prepared, sources, origins?[index]),
        ),
    ];
  }

  OutgoingMessage? _sendNow(OutboxStagedSend<OutgoingPayload> staged) {
    final message = binding.send(
      staged.send,
      payload: staged.payload,
      origins: staged.origins,
      itemOf: staged.itemOf,
    );
    if (message != null) _tellStarted(message);
    return message;
  }

  /// [sendPlanned] at the platform's pace for a pick split into several
  /// messages: each message goes in once its items' previews are read, one
  /// after another, or all together once every one's are. The gap between the
  /// rows is that read, so each row appears with its pictures and slides in
  /// on its own.
  ///
  /// Answers each message as [sendPlanned] does, once the last one is in;
  /// [onAccepted] hears of each accepted one as it goes in. A message whose
  /// turn comes after the outbox is disposed is not sent (null). [atBottom]
  /// is read at each message's turn, null with no list open by then.
  Future<List<OutgoingMessage?>> sendPlannedInTurn(
    List<PlannedSend> sends, {
    required List<String> bodies,
    Map<AttachItemId, PreparedMedia> prepared = const {},
    Map<AttachItemId, PublishSource> sources = const {},
    List<List<Rect?>>? origins,
    bool? Function()? atBottom,
    void Function(OutgoingMessage message)? onAccepted,
  }) {
    _checkBodies(sends, bodies);
    return binding.sendInTurn(
      [
        for (final (index, send) in sends.indexed)
          _staged(send, bodies[index], prepared, sources, origins?[index]),
      ],
      atBottom: atBottom,
      onAccepted: (message) {
        _tellStarted(message);
        onAccepted?.call(message);
      },
      wait: OutgoingAttachments.previewWait,
    );
  }

  static void _checkBodies(List<PlannedSend> sends, List<String> bodies) {
    if (bodies.length != sends.length) {
      throw ArgumentError.value(bodies.length, 'bodies', 'One per send.');
    }
  }

  OutboxStagedSend<OutgoingPayload> _staged(
    PlannedSend send,
    String body,
    Map<AttachItemId, PreparedMedia> prepared,
    Map<AttachItemId, PublishSource> sources,
    List<Rect?>? origins,
  ) {
    // As its turn comes, not before: a message never sent mints no key.
    late final stage = _attachments.stage(send, prepared);
    return OutboxStagedSend(
      send,
      payload: (sentAt) => _payloadOf(
        body,
        sentAt,
        items: _attachments.withKeptPreviews(stage.items),
      ),
      ready: () => _attachments.readPreviews(stage),
      origins: origins,
      itemOf: (item, form) => _attachments.sendItemOf(
        item,
        form,
        prepared: prepared,
        sources: sources,
        keys: stage.keys,
      ),
    );
  }

  OutgoingPayload _payloadOf(
    String body,
    DateTime sentAt, {
    Map<String, Object?> extras = const {},
    List<OutgoingMediaItem> items = const [],
  }) => OutgoingPayload.fromWire(
    sender: _session.user?.name ?? '',
    body: body,
    extras: extras,
    items: items,
    sentAt: sentAt,
  );

  // The server shows the chat's peers that media is on its way.
  void _tellStarted(OutgoingMessage message) {
    if (message.items.isNotEmpty) {
      _$remote?.sendStarted(message.clientMessageId);
    }
  }

  // --- The open chat ---------------------------------------------------------

  /// Edits the message at [id]: its text becomes [body]; its media and
  /// payload stay. The row shows the edit at once, marked edited, with the
  /// clock until the server applies it. A message not sent yet is not edited.
  void edit(int id, String body) => binding.edit(
    id,
    MessageEdit(body: body, editedAt: DateTime.now().toUtc()),
  );

  /// Takes [item] out of the album at [id]; its other items and its caption
  /// stay, and a message left with nothing is deleted. A confirmed message's
  /// change is the server's to keep.
  ///
  /// Not a pending edit: [MessageEdit] carries a text alone.
  void removeItem(int id, MediaItemId item) {
    final binding = this.binding;
    if (_$source?.getMessage(id) case final UserChatMessage message) {
      final rest = [
        for (final kept in message.media)
          if (kept.id != item) kept,
      ];
      if (rest.isEmpty) {
        binding.deleteMessages([id]);
        return;
      }
      if (!binding.isSendingAt(id) && !binding.isFailedAt(id)) {
        _$remote?.removeItem(binding.serverIdOf(id), item);
      }
      _$source?.updateMessage(
        UserChatMessage.preParsed(
          id: message.id,
          sender: message.sender,
          senderId: message.senderId,
          createdAt: message.createdAt,
          updatedAt: DateTime.now(),
          body: message.body,
          isProtected: message.isProtected,
          media: rest,
          payload: message.payload,
        ),
        reason: 'delete-item',
      );
    }
  }

  /// Puts the chat's read mark at [upTo], a server message id, through the
  /// action log; a chat not open yet may be read too (from its notification).
  void markRead(int upTo) => switch (_$binding) {
    final binding? => binding.markRead(upTo),
    null => _actions.put(chatId, ChatAction.readMark(upTo)),
  };

  /// [id], or the nearest older id when the message at [id] is one the
  /// chat does not hold and the server keeps deleted: where a reading
  /// position saved on a message since deleted lands, before any row of
  /// the chat is loaded.
  int keptAtOrBefore(int id) {
    final (remote, source) = (_$remote, _$source);
    if (remote == null || source == null) return id;
    final oldest = source.oldestKnownId ?? 0;
    var probe = id;
    while (probe > oldest &&
        source.getMessage(probe) == null &&
        remote.isDeleted(binding.serverIdOf(probe))) {
      probe--;
    }
    return probe;
  }

  // --- The end ---------------------------------------------------------------

  /// Ends the chat's binding and stops hearing the server. The source stays
  /// for the outbox to let go of; [freeSource] follows it.
  void dispose() {
    unawaited(_$deliveries?.cancel());
    _$deliveries = null;
    _$stopReadPoint?.call();
    _$stopReadPoint = null;
    _$binding?.dispose();
    _$noticeListeners.clear();
  }

  /// Frees the chat's message source, once the outbox is disposed.
  void freeSource() => _$source?.dispose();
}
