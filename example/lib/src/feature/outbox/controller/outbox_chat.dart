import 'dart:async';
import 'dart:ui' show Rect;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart' show AttachSentEdits;
import 'package:chat_capabilities/chat_capabilities.dart'
    show
        CapabilityAction,
        CapabilityFeedback,
        ChatCapabilities,
        ChatCapabilitiesSource;
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/chat_reactions_host_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/lost_sources.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_attachments.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatReactions, UnreadReactionsController;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:listen/listen.dart' show ValueNotifier;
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
  /// [messages] the account's server. The outgoing items are known to [media],
  /// the edits of what is sent are kept by what [sentEdits] answers, and
  /// [lostSources] finds a failed item's bytes again. [ownReceipts], asked at [bind], takes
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
    required ReactorsSource reactors,
    required AccountSession session,
    required ChatActions actions,
    required OutgoingAttachments attachments,
    required OutgoingMedia media,
    required LostSources lostSources,
    required AttachSentEdits? Function() sentEdits,
    required OutgoingReceipts? Function() ownReceipts,
    required ChatOutbox<OutgoingPayload> outbox,
    required OutgoingClock clock,
    required this.rows,
    required this.holdFiles,
  }) : _makeBinding = makeBinding,
       _messages = messages,
       _reactors = reactors,
       _session = session,
       _actions = actions,
       _attachments = attachments,
       _media = media,
       _lostSources = lostSources,
       _sentEdits = sentEdits,
       _ownReceipts = ownReceipts,
       _outbox = outbox,
       _clock = clock;

  /// The chat.
  final ChatId chatId;

  /// Keeps the files of every message as they are until the callback returned
  /// is called; see [AppOutbox.holdFiles].
  final VoidCallback Function() holdFiles;

  /// Makes the chat's rows of what the user sends.
  final OutboxRowAdapter<OutgoingPayload, MessageEdit> rows;

  final OutboxBinding Function(ChatDataSource source, DeliveryChat delivery)
  _makeBinding;
  final AccountMessages _messages;
  final ReactorsSource _reactors;
  final AccountSession _session;
  final ChatActions _actions;
  final OutgoingAttachments _attachments;
  final OutgoingMedia _media;
  final LostSources _lostSources;
  final AttachSentEdits? Function() _sentEdits;
  final OutgoingReceipts? Function() _ownReceipts;
  // What the chat sends through until it is bound.
  final ChatOutbox<OutgoingPayload> _outbox;
  final OutgoingClock _clock;

  ChatDataSource? _$source;
  OutboxBinding? _$binding;

  /// The chat on the server, from [bind]; null where the server has nothing
  /// more to say of it.
  OpenChatFeed? _$feed;
  StreamSubscription<OutboxStoredMessage>? _$deliveries;
  void Function()? _$stopReadPoint;
  bool _$disposed = false;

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
    _tellLostEdit(message);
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

  // The messages seen on their way in this run.
  final Set<ClientMessageId> _$underWay = {};

  // Tells of a message that failed now for an edit that is lost; one a
  // restart read back failed was told of then.
  void _tellLostEdit(OutgoingMessage message) {
    switch (message.status) {
      case OutgoingStatus$Preparing() ||
          OutgoingStatus$Uploading() ||
          OutgoingStatus$Publishing():
        _$underWay.add(message.clientMessageId);
      case OutgoingStatus$Failed():
        if (!_$underWay.remove(message.clientMessageId)) return;
        unawaited(
          _lostSources.isEditLost(message).then((lost) {
            if (lost) _tell(OutboxNotice.editLost(message));
          }),
        );
      case OutgoingStatus$Sent() || OutgoingStatus$Cancelled():
        _$underWay.remove(message.clientMessageId);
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
      )
      ..addReactedListener(_showServerReactions)
      ..addOpenedListener(_showOpened)
      ..addHistoryStaleListener(_showServerMarks);
    _$source = source;
    // Before the restore puts any row in: the server counts on from the
    // history the source holds.
    final remote = _$feed = _messages.openChat(chatId, source);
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

  /// Restores the chat ([OutboxChatBinding.restore]), its reactions and what
  /// was opened with it;
  /// awaited on every open, after [bind].
  Future<void> restore() async {
    _$restoring++;
    try {
      await binding.restore();
    } finally {
      _$restoring--;
    }
    if (_$disposed) return;
    if (!_$followsData) {
      _$followsData = true;
      _$source?.addDataListener(_onData);
    }
    _showServerMarks();
    reactions.refresh();
    unreadReactions?.restored();
  }

  int _$restoring = 0;

  /// Whether what is sent now has no row until the chat is restored: the
  /// messages before it are still being read.
  bool get _sendsAhead => _$binding == null || _$restoring > 0;

  ChatCapabilitiesSource? _$early;

  /// What the user may do, for the outbox to weigh a send by: what the open
  /// chat follows, or what [followCapabilities] was given before it is.
  ChatCapabilitiesSource? get capabilities =>
      _$binding?.capabilities ?? _$early;

  /// Weighs what is sent before the chat is there by [source], until the
  /// function answered is called.
  VoidCallback followCapabilities(ChatCapabilitiesSource source) {
    _$early = source;
    return () {
      if (identical(_$early, source)) _$early = null;
    };
  }

  // --- What the server keeps beside a message --------------------------------

  bool _$followsData = false;
  bool _$marksScheduled = false;

  // A data change may bring a shipped row, which is read without what the
  // server keeps beside it: that shows once the change is through.
  void _onData() {
    final feed = _$feed;
    if (_$marksScheduled ||
        feed == null ||
        feed.reacted.isEmpty && feed.opened.isEmpty) {
      return;
    }
    _$marksScheduled = true;
    scheduleMicrotask(() {
      _$marksScheduled = false;
      if (!_$disposed) _showServerMarks();
    });
  }

  void _showServerMarks() {
    _showServerReactions();
    if (_$feed case final remote?) _showOpened(remote.opened);
  }

  // The rows of the server's [messages] say that their content was opened:
  // nothing closes one again.
  void _showOpened(Map<int, DateTime?> messages) {
    final binding = _$binding;
    if (binding == null) return;
    for (final MapEntry(key: serverId, value: at) in messages.entries) {
      if (binding.rowOfServer(serverId) case final id?) {
        if (_$source?.getMessage(id) case final ChatMessage$User row
            when !row.contentOpened) {
          binding.replaceRow(row.withContentOpened(at: at), reason: 'opened');
        }
      }
    }
  }

  // --- Reactions -------------------------------------------------------------

  /// The chat's reactions: what each message shows and what a choice does.
  late final ChatReactions reactions = ChatReactions(
    chat: chatId,
    host: ChatReactionsHost$Outbox(
      chatId: chatId,
      actions: _actions,
      me: () => _session.user?.id ?? const UserId(0),
      reactors: _reactors,
      takesReactionsAt: (id) =>
          !(_$source?.getMessage(id)?.selfDestructs ?? false),
      serverIdAt: (id) => switch (_$binding) {
        final binding?
            when _$source?.getMessage(id) is ChatMessage$User &&
                !binding.isSendingAt(id) &&
                !binding.isFailedAt(id) =>
          binding.serverIdOf(id),
        _ => null,
      },
      serverReactionsAt: (id) => switch (_$source?.getMessage(id)) {
        ChatMessage$User(:final reactions) => reactions,
        _ => null,
      },
      keep: _keepReactions,
      capabilities: () =>
          (_$binding?.capabilities?.value ?? const ChatCapabilities())
              .reactions,
      feedback: () => feedback,
      onRulesRefused: () => onReactionRefused?.call(),
    ),
  );

  /// Told when the server refused a reaction by the chat's rules: those the
  /// open chat holds are out of date. The open chat's, which takes it back as
  /// it closes.
  VoidCallback? onReactionRefused;

  /// The open chat's unread reactions, which hear when their reads end; the
  /// open chat's, which takes it back as it closes.
  UnreadReactionsController? unreadReactions;

  /// The outbox's `onSettled` for this chat's actions, bound or not.
  void onActionSettled(ActionSettlement settlement) {
    ChatReactionsHost$Outbox.settle(reactions, settlement);
    if (settlement.pending.action
        case ChatAction$ReadReactions() || ChatAction$ReadAllReactions()) {
      unreadReactions?.settled();
    }
    _$binding?.onActionSettled(settlement);
  }

  // The server took the user's set on the message [serverId]: the row shows
  // it ([taken]) as the server's from here on, before the server's own
  // picture comes through account sync.
  void _keepReactions(
    int serverId,
    MessageReactions Function(MessageReactions? server) taken,
  ) {
    if (_$feed case final remote?) {
      _showReactions(serverId, (_) => remote.reactionsOf(serverId));
    } else {
      _showReactions(serverId, taken);
    }
  }

  // The rows of the server's [messages] show the reactions it has of them now;
  // of every message it has any on, unless given. A chat whose server says
  // nothing more reads its messages again itself.
  void _showServerReactions([Set<int>? messages]) {
    if (_$feed case final remote?) {
      for (final serverId in [...messages ?? remote.reacted]) {
        _showReactions(serverId, (_) => remote.reactionsOf(serverId));
      }
    }
  }

  void _showReactions(
    int serverId,
    MessageReactions? Function(MessageReactions? shown) of,
  ) {
    final binding = _$binding;
    final id = binding?.rowOfServer(serverId);
    if (binding == null || id == null) return;
    if (_$source?.getMessage(id) case final ChatMessage$User row) {
      final picture = of(row.reactions);
      final shown = (picture?.isEmpty ?? true) ? null : picture;
      if (row.reactions == shown) return;
      binding.replaceRow(row.withReactions(shown), reason: 'reactions');
    }
  }

  // --- Sending ---------------------------------------------------------------

  /// Sends [body] (its [extras] beside it) as a text message; null when the
  /// chat's capabilities refuse it. [atBottom] is whether the list shows its
  /// newest message now, null with no list open.
  ///
  /// The chat may still be on its way in, as for every send here: the message
  /// is on its way then, and its row comes with the chat's ([restore]).
  OutgoingMessage? sendText(
    String body, {
    Map<String, Object?> extras = const {},
    bool? atBottom,
  }) => _send(
    OutboxStagedSend(
      PlannedSend.text(RichText.plain(body)),
      payload: (sentAt) => _payloadOf(body, sentAt, extras: extras),
    ),
    atBottom: atBottom,
  );

  /// As [sendText], for a chat that is closed: [capabilities] are what the user
  /// may do there. Null when they refuse it.
  OutgoingMessage? sendTextClosed(
    String body, {
    required ChatCapabilities capabilities,
  }) {
    if (!capabilities.writeAccess.canWrite ||
        capabilities.sending.reasonFor(CapabilityAction.sendText) != null) {
      return null;
    }
    final weighed = ValueNotifier(capabilities);
    final unfollow = followCapabilities(weighed);
    try {
      return sendText(body);
    } finally {
      unfollow();
      weighed.dispose();
    }
  }

  OutgoingMessage? _send(
    OutboxStagedSend<OutgoingPayload> staged, {
    bool? atBottom,
  }) => switch (_$binding) {
    final binding? => binding.send(
      staged.send,
      payload: staged.payload,
      origins: staged.origins,
      itemOf: staged.itemOf,
      atBottom: atBottom,
      ahead: _sendsAhead,
    ),
    null => _started(
      _outbox.send(
        chatId,
        staged.send,
        payload: staged.payload(_clock.stamp(chatId)),
        itemOf: staged.itemOf,
        ahead: true,
      ),
    ),
  };

  // Tells the start of a send no binding tells.
  OutgoingMessage? _started(OutgoingMessage? message) {
    if (message != null) {
      _tell(OutboxNotice.sendPhase(message, OutboxSendPhase.started));
    }
    return message;
  }

  /// Sends the recording [take], which [itemOf] knows the keys and the source
  /// of, as [itemId]; null when the chat's capabilities refuse it. [origin] is
  /// where the control that recorded it lets it go, [facts] what its message
  /// says of it.
  OutgoingMessage? sendTake(
    OutgoingTake take, {
    required OutgoingMediaItem facts,
    required OutgoingTakeResolver itemOf,
    required MediaItemId itemId,
    Rect? origin,
  }) {
    OutgoingPayload payload(DateTime sentAt) =>
        _payloadOf('', sentAt, items: [facts]);
    if (_$binding case final binding?) {
      return binding.sendTake(
        take,
        payload: (_, sentAt) => payload(sentAt),
        itemOf: itemOf,
        itemId: itemId,
        origin: origin,
        ahead: _sendsAhead,
      );
    }
    final sentAt = _clock.stamp(chatId);
    return _started(
      _outbox.sendTake(
        chatId,
        take,
        payload: (_) => payload(sentAt),
        itemOf: itemOf,
        itemId: itemId,
        ahead: true,
      ),
    );
  }

  /// The row of the user's [message] as the chat will show it, before the
  /// chat has it.
  IChatMessage rowOf(OutgoingMessage message) {
    final payload = const OutgoingPayloadCodec$Json().decode(message.payload);
    return rows.rowOf(message, payload, at: payload.sentAt ?? _clock.now());
  }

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
    final message = _send(staged);
    if (message != null) _tellStarted(message, staged.send);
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
    final staged = [
      for (final (index, send) in sends.indexed)
        _staged(send, bodies[index], prepared, sources, origins?[index]),
    ];
    final binding = _$binding;
    if (binding == null) return _sendEachReady(staged, onAccepted);
    return binding.sendInTurn(
      staged,
      atBottom: atBottom,
      ahead: () => _sendsAhead,
      onAccepted: (message, staged) {
        _tellStarted(message, staged.send);
        onAccepted?.call(message);
      },
      wait: OutgoingAttachments.previewWait,
    );
  }

  // Before the chat is there: each message with its pictures, and no rows to
  // appear one after another.
  Future<List<OutgoingMessage?>> _sendEachReady(
    List<OutboxStagedSend<OutgoingPayload>> sends,
    void Function(OutgoingMessage message)? onAccepted,
  ) async {
    final messages = <OutgoingMessage?>[];
    for (final staged in sends) {
      try {
        await staged.ready?.call().timeout(OutgoingAttachments.previewWait);
      } on Object {
        // It goes without what failed or was late.
      }
      final message = _$disposed ? null : _sendNow(staged);
      if (message != null) onAccepted?.call(message);
      messages.add(message);
    }
    return messages;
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

  // The server shows the chat's peers that media is on its way, and the edits
  // of what [send] sends are kept until its job is over.
  void _tellStarted(OutgoingMessage message, PlannedSend send) {
    for (final item in switch (send) {
      PlannedSend$Single(:final item) => [item],
      PlannedSend$Group(:final items) => items,
      PlannedSend$Text() => const <AttachItem>[],
    }) {
      unawaited(_sentEdits()?.keep(item));
    }
    if (message.items.isNotEmpty) {
      _$feed?.sendStarted(message.clientMessageId);
    }
  }

  // --- The open chat ---------------------------------------------------------

  /// Edits the message at [id]: its text becomes [body]; its media and
  /// payload stay. The row shows the edit at once, marked edited, with the
  /// clock until the server applies it. A message not sent yet is not edited.
  ///
  /// The items named by [spoilers] go behind a spoiler, or come from behind
  /// it, with the same edit.
  void edit(int id, String body, {Map<MediaItemId, bool> spoilers = const {}}) {
    if (_$source?.getMessage(id) case final ChatMessage$User message) {
      binding.edit(
        id,
        MessageEdit(
          body: body,
          editedAt: DateTime.now().toUtc(),
          media: [
            for (final item in _mediaUnderEdit(id, message))
              switch (spoilers[item.shown.id]) {
                final spoiler? => item.withSpoiler(spoiler: spoiler),
                null => item,
              },
          ],
        ),
      );
    }
  }

  /// Whether this chat's messages take new media ([replaceMedia]).
  bool get takesMedia => _messages.takesMedia;

  /// Puts [item] in the message at [id], in the place of its item
  /// [replacing], and [body] as its text (its own unless given): one edit,
  /// which prepares and uploads the item and is applied as one. The row shows
  /// the new media at once, with its upload's progress, and the clock; a
  /// failed upload, a refusal or a cancelled edit brings back the version
  /// before. The date and the place in the album stay.
  ///
  /// The bytes come from [prepared], or from [source] (prepared in the
  /// edit's own job), as an item of [sendPlanned]'s. [replacing] may be left
  /// out for a message with one item, and is for one without any, which gets
  /// its first.
  ///
  /// Null, and nothing changes, when the message cannot take the edit: it is
  /// not sent yet, the item to replace is gone, the chat's limits refuse the
  /// new one (the chat's denial feedback says so), or the server takes no
  /// media ([takesMedia]). Whether the user may edit at all is asked before,
  /// by the edit policy.
  PendingEditOutcome? replaceMedia(
    int id,
    AttachItem item, {
    MediaItemId? replacing,
    String? body,
    PreparedMedia? prepared,
    PublishSource? source,
    SendForm form = SendForm.media,
  }) {
    final binding = this.binding;
    if (!takesMedia || binding.isSendingAt(id) || binding.isFailedAt(id)) {
      return null;
    }
    final message = switch (_$source?.getMessage(id)) {
      final ChatMessage$User message => message,
      _ => null,
    };
    if (message == null) return null;
    final place = switch ((replacing, message.media)) {
      (final replacing?, final media)
          when media.any((item) => item.id == replacing) =>
        replacing,
      (_?, _) => null,
      (null, []) => MediaItemId('edit:${_media.mint().encoded}'),
      (null, [final only]) => only.id,
      (null, _) => throw ArgumentError.notNull('replacing'),
    };
    if (place == null || !binding.acceptsEditItem(item, form: form)) {
      return null;
    }
    final files = {item.id: ?prepared};
    final stage = _attachments.stage(
      PlannedSend.single(item, form: form),
      files,
    );
    final facts = stage.items.single;
    if (facts.mediaDescriptor case final descriptor?) {
      // Kept for the server's copy of the message.
      unawaited(_media.readPreview(descriptor));
    }
    final sent = _attachments.sendItemOf(
      item,
      form,
      prepared: files,
      sources: {item.id: ?source},
      keys: stage.keys,
    );
    final brought = MessageEditItem(
      shown: facts.toMediaItem(id: place, localKey: sent.localKey),
      outgoing: facts,
      upload: MessageEditUpload(sent.source, fingerprint: sent.fingerprint),
    );
    final before = _mediaUnderEdit(id, message);
    final edit = MessageEdit(
      body: body ?? message.content,
      editedAt: DateTime.now().toUtc(),
      media: [
        for (final item in before) item.shown.id == place ? brought : item,
        if (!before.any((item) => item.shown.id == place)) brought,
      ],
    );
    final outcome = binding.edit(
      id,
      edit,
      // Every item the server has not confirmed: one an edit still on its
      // way brought goes with this one, which takes that edit's place.
      items: {
        for (final item in edit.uploads)
          if ((item.outgoing, item.upload) case (
            final outgoing?,
            final upload?,
          ))
            item.shown.id: OutgoingSendItem(
              localKey: OutgoingMediaItem.localKeyOf(outgoing.mediaKey),
              mediaKey: outgoing.mediaKey,
              source: upload.source,
              fingerprint: upload.fingerprint,
              fileName: outgoing.fileName,
            ),
      },
    );
    if (binding.isEditPendingAt(id)) unawaited(_sentEdits()?.keep(item));
    return outcome;
  }

  // The media the row at [id] shows now, with what a pending edit of it
  // still has to bring.
  List<MessageEditItem> _mediaUnderEdit(int id, ChatMessage$User message) {
    final pending = binding.pendingEditAt(id)?.edit.media;
    final kept = pending == null
        ? keptMediaAt(id)
        : const <MediaItemId, OutgoingMediaItem>{};
    final byId = {
      for (final item in pending ?? const <MessageEditItem>[])
        item.shown.id: item,
    };
    return [
      for (final item in message.media)
        byId[item.id] ?? MessageEditItem(shown: item, outgoing: kept[item.id]),
    ];
  }

  /// What the server keeps of the user's media items of the message at row
  /// [id]; empty for a server that says nothing of it.
  Map<MediaItemId, OutgoingMediaItem> keptMediaAt(int id) => switch ((
    _$feed,
    _$binding,
  )) {
    (final remote?, final binding?) => remote.mediaOf(binding.serverIdOf(id)),
    _ => const {},
  };

  /// Retries the failed message at row [id]; null for any other row. One whose
  /// source was lost asks the user for it through [askForSource] where it has
  /// to ([LostSources]); null too when they gave none.
  Future<OutgoingRetryOutcome?> retryAt(
    int id, {
    AskForLostSource? askForSource,
  }) => binding.retryAt(
    id,
    sourcesFor: switch (askForSource) {
      final ask? => (message) => _lostSources.find(message, ask),
      null => null,
    },
  );

  /// Takes [item] out of the album at [id]; its other items and its caption
  /// stay, and a message left with nothing is deleted. A confirmed message's
  /// change is the server's to keep. An edit on its way that brings the item
  /// is cancelled first.
  void removeItem(int id, MediaItemId item) {
    final binding = this.binding;
    if (binding
            .pendingEditAt(id)
            ?.edit
            .uploads
            .any((brought) => brought.shown.id == item) ??
        false) {
      binding.cancelEditAt(id);
    }
    if (_$source?.getMessage(id) case final ChatMessage$User message) {
      final rest = [
        for (final kept in message.media)
          if (kept.id != item) kept,
      ];
      if (rest.isEmpty) {
        binding.deleteMessages([id]);
        return;
      }
      if (!binding.isSendingAt(id) && !binding.isFailedAt(id)) {
        unawaited(_removeOnServer(binding.serverIdOf(id), item, of: message));
      }
      _$source?.updateMessage(
        message.copyWith(updatedAt: DateTime.now(), media: rest),
        reason: 'delete-item',
      );
    }
  }

  // The server takes [item] out of its message [serverId]; one it did not take
  // out is back in the row, where [of] had it.
  Future<void> _removeOnServer(
    int serverId,
    MediaItemId item, {
    required ChatMessage$User of,
  }) async {
    if (await _$feed?.removeItem(serverId, item) ?? true) return;
    final id = _$disposed ? null : _$binding?.rowOfServer(serverId);
    if (id == null) return;
    if (_$source?.getMessage(id) case final ChatMessage$User row) {
      final shown = {for (final kept in row.media) kept.id: kept};
      _$source?.updateMessage(
        row.copyWith(
          updatedAt: of.updatedAt,
          media: [
            for (final had in of.media)
              if (had.id == item) had else ?shown[had.id],
          ],
        ),
        reason: 'delete-item-refused',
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
    final (remote, source) = (_$feed, _$source);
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
    _$disposed = true;
    if (_$followsData) _$source?.removeDataListener(_onData);
    _$binding?.dispose();
    reactions.dispose();
    _$noticeListeners.clear();
  }

  /// Frees the chat's message source, once the outbox is disposed.
  void freeSource() => _$source?.dispose();
}
